# Kubernetes Security Lab

A small, hands-on lab that demonstrates core Kubernetes hardening controls — the same controls I apply in cloud security work: least-privilege identity, restricted workloads, and deny-by-default networking.

> Status: manifests are YAML-validated and covered by a local validation script. Run it on a local cluster (kind/minikube) and capture the verification output before treating screenshots/results as proof.

## What this shows

| Control | How it's demonstrated |
|---|---|
| Pod Security Standards | Namespace enforces the `restricted` profile — root, privileged, and host-namespace pods are rejected |
| Least-privilege RBAC | A read-only service account can list pods/services but cannot read secrets or delete anything |
| Workload identity hygiene | App pods run with `automountServiceAccountToken: false` and a dedicated, permissionless service account |
| Deny-by-default networking | NetworkPolicies block all traffic, then explicitly allow DNS and frontend → backend only |
| Hardened containers | Non-root, read-only root filesystem, all Linux capabilities dropped, seccomp `RuntimeDefault`, resource limits, health probes |
| Policy as code (optional) | Kyverno policies requiring non-root containers, no privileged mode, and resource limits |

Control mapping notes (NIST 800-53 families) are in [docs/control-mapping.md](docs/control-mapping.md). This is a lab, not a compliance claim.

## Architecture

```
namespace: secure-app  (Pod Security: restricted)
├── frontend  (nginx-unprivileged, non-root, read-only FS)
│     └── allowed egress: DNS + backend:8080 only
├── backend   (nginx-unprivileged, non-root, read-only FS)
│     └── allowed ingress: frontend only
├── service account: app-workload  (no permissions, token not mounted)
└── service account: app-reader    (get/list/watch pods + services only)
```

## Prerequisites

- `kubectl`
- A local cluster: [kind](https://kind.sigs.k8s.io/) or minikube
- **A NetworkPolicy-enforcing CNI** (Calico or Cilium). kind's default CNI does **not** enforce NetworkPolicies, so the network tests will appear to "fail open" without one. The included `kind-config.yaml` disables the default CNI so you can install Calico/Cilium.

## Run it

```bash
# 1. Create the cluster (kind example)
kind create cluster --name k8s-security-lab --config kind-config.yaml
# Install Calico or Cilium per its official docs, then wait for nodes Ready:
kubectl get nodes

# 2. Deploy the lab
./scripts/setup.sh

# 3. Verify the controls
./scripts/verify.sh

# 4. Try to break it — this pod should be REJECTED by Pod Security Standards
kubectl apply -f examples/bad-pod.yaml

# 5. Clean up
./scripts/teardown.sh
kind delete cluster --name k8s-security-lab
```

## What "good" looks like

`verify.sh` checks, and prints PASS/FAIL for:

1. Frontend and backend pods are Running.
2. `app-reader` **can** list pods, and **cannot** get secrets or delete pods (`kubectl auth can-i`).
3. A privileged/root pod is rejected in the restricted namespace.
4. Frontend **can** reach backend on port 8080.
5. Frontend **cannot** reach the internet (egress is deny-by-default).

## Optional: Kyverno policies

If [Kyverno](https://kyverno.io/) is installed in the cluster:

```bash
kubectl apply -f manifests/04-kyverno-policies.yaml
```

This adds admission policies requiring `runAsNonRoot`, forbidding privileged containers, and requiring CPU/memory limits — defense in depth alongside Pod Security Standards.

## Validate without a cluster

```bash
python3 tests/validate_manifests.py
```

Checks that every manifest parses and that workload containers keep their hardening settings (non-root, no privilege escalation, capabilities dropped, limits set, token automount off).

## Trade-offs / what I'd do in production

- **Identity:** in AKS/EKS/GKE, bind workloads to cloud identity (e.g. Microsoft Entra Workload ID) instead of static credentials, and scope each workload to only the cloud resources it needs.
- **Images:** pin by digest, scan in CI, sign images, and verify signatures at admission.
- **Secrets:** use an external secrets manager with short-lived, scoped access — never commit secrets to Git.
- **Egress:** allow-list specific external endpoints through a controlled egress path rather than broad internet access.
- **Audit:** ship Kubernetes audit logs and runtime detections to a SIEM (e.g. Microsoft Sentinel) with alerting on privilege grants and exec into pods.

## Author

Gil Silva — Cloud Security Engineer. Former Microsoft Cloud Security Engineer (Azure Government Cloud); cybersecurity consultant focused on Azure, Kubernetes, and FedRAMP/NIST-aligned security.
