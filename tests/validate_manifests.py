#!/usr/bin/env python3
"""Validate lab manifests without a cluster.

Checks YAML parses and workload containers keep their hardening.
Requires PyYAML:  pip install pyyaml
"""
import pathlib
import sys

import yaml

ROOT = pathlib.Path(__file__).resolve().parent.parent
failures = []


def check(cond, msg):
    print(("PASS: " if cond else "FAIL: ") + msg)
    if not cond:
        failures.append(msg)


docs = []
for path in sorted(ROOT.rglob("*.yaml")):
    try:
        loaded = [d for d in yaml.safe_load_all(path.read_text()) if d]
    except yaml.YAMLError as exc:
        check(False, f"{path.relative_to(ROOT)} parses ({exc})")
        continue
    check(True, f"{path.relative_to(ROOT)} parses ({len(loaded)} docs)")
    docs.extend(loaded)

deployments = [d for d in docs if d.get("kind") == "Deployment"]
check(len(deployments) == 2, "two deployments (frontend, backend)")

for dep in deployments:
    name = dep["metadata"]["name"]
    pod = dep["spec"]["template"]["spec"]
    check(pod.get("automountServiceAccountToken") is False,
          f"{name}: service account token not automounted")
    check(pod.get("securityContext", {}).get("runAsNonRoot") is True,
          f"{name}: pod runs as non-root")
    check(pod.get("securityContext", {}).get("seccompProfile", {}).get("type") == "RuntimeDefault",
          f"{name}: seccomp RuntimeDefault")
    for container in pod["containers"]:
        sc = container.get("securityContext", {})
        check(sc.get("allowPrivilegeEscalation") is False,
              f"{name}: no privilege escalation")
        check(sc.get("readOnlyRootFilesystem") is True,
              f"{name}: read-only root filesystem")
        check(sc.get("capabilities", {}).get("drop") == ["ALL"],
              f"{name}: all capabilities dropped")
        limits = container.get("resources", {}).get("limits", {})
        check("cpu" in limits and "memory" in limits,
              f"{name}: cpu/memory limits set")
        check(":latest" not in container["image"] and ":" in container["image"],
              f"{name}: image pinned to a version tag")

roles = [d for d in docs if d.get("kind") == "Role"]
for role in roles:
    resources = [r for rule in role.get("rules", []) for r in rule.get("resources", [])]
    check("secrets" not in resources,
          f"role {role['metadata']['name']}: no access to secrets")

policies = [d for d in docs if d.get("kind") == "NetworkPolicy"]
check(any(p["metadata"]["name"] == "default-deny-all" for p in policies),
      "default-deny NetworkPolicy present")

ns = [d for d in docs if d.get("kind") == "Namespace"]
check(ns and ns[0]["metadata"]["labels"].get(
    "pod-security.kubernetes.io/enforce") == "restricted",
    "namespace enforces restricted Pod Security Standards")

print(f"\n{'ALL CHECKS PASSED' if not failures else f'{len(failures)} FAILURES'}")
sys.exit(1 if failures else 0)
