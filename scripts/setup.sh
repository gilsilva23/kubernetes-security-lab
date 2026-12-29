#!/usr/bin/env bash
# Deploy the Kubernetes security lab to the current kubectl context.
set -euo pipefail
cd "$(dirname "$0")/.."

command -v kubectl >/dev/null || { echo "kubectl not found"; exit 1; }
echo "Context: $(kubectl config current-context)"

kubectl apply -f manifests/00-namespace.yaml
kubectl apply -f manifests/01-rbac.yaml
kubectl apply -f manifests/02-app.yaml
kubectl apply -f manifests/03-network-policies.yaml

echo "Waiting for deployments..."
kubectl -n secure-app rollout status deployment/frontend --timeout=120s
kubectl -n secure-app rollout status deployment/backend --timeout=120s
kubectl -n secure-app get pods,svc,networkpolicy
echo "Done. Run ./scripts/verify.sh"
