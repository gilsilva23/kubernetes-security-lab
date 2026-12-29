#!/usr/bin/env bash
# Verify each security control. Prints PASS/FAIL per check.
set -uo pipefail
NS=secure-app
PASS=0; FAIL=0
ok()   { echo "PASS: $1"; PASS=$((PASS+1)); }
bad()  { echo "FAIL: $1"; FAIL=$((FAIL+1)); }

echo "== Pods running =="
for app in frontend backend; do
  phase=$(kubectl -n "$NS" get pod -l app="$app" -o jsonpath='{.items[0].status.phase}' 2>/dev/null)
  [ "$phase" = "Running" ] && ok "$app pod Running" || bad "$app pod phase=$phase"
done

echo "== RBAC least privilege (app-reader) =="
SA="system:serviceaccount:$NS:app-reader"
[ "$(kubectl auth can-i list pods -n "$NS" --as="$SA")" = "yes" ] \
  && ok "app-reader can list pods" || bad "app-reader cannot list pods"
[ "$(kubectl auth can-i get secrets -n "$NS" --as="$SA")" = "no" ] \
  && ok "app-reader cannot get secrets" || bad "app-reader CAN get secrets"
[ "$(kubectl auth can-i delete pods -n "$NS" --as="$SA")" = "no" ] \
  && ok "app-reader cannot delete pods" || bad "app-reader CAN delete pods"

echo "== Pod Security Standards (restricted) =="
if kubectl apply -f "$(dirname "$0")/../examples/bad-pod.yaml" >/dev/null 2>&1; then
  bad "privileged/root pod was ADMITTED (PSS not enforced)"
  kubectl -n "$NS" delete pod bad-pod --ignore-not-found >/dev/null
else
  ok "privileged/root pod rejected"
fi

echo "== Network policies =="
FRONTEND=$(kubectl -n "$NS" get pod -l app=frontend -o jsonpath='{.items[0].metadata.name}')
if kubectl -n "$NS" exec "$FRONTEND" -- wget -qO- --timeout=5 http://backend:8080/ >/dev/null 2>&1; then
  ok "frontend can reach backend:8080"
else
  bad "frontend cannot reach backend:8080"
fi
if kubectl -n "$NS" exec "$FRONTEND" -- wget -qO- --timeout=5 https://example.com/ >/dev/null 2>&1; then
  bad "frontend CAN reach the internet (NetworkPolicy CNI not enforcing?)"
else
  ok "frontend cannot reach the internet (deny-by-default egress)"
fi

echo
echo "Result: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
