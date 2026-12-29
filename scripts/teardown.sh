#!/usr/bin/env bash
set -euo pipefail
kubectl delete namespace secure-app --ignore-not-found
echo "Lab namespace deleted. Delete the kind cluster with:"
echo "  kind delete cluster --name k8s-security-lab"
