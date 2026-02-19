#!/usr/bin/env bash
# Quick RBAC risk review: cluster-admin bindings, wildcard roles, secret readers.
set -euo pipefail

echo "== Subjects bound to cluster-admin"
kubectl get clusterrolebindings -o json | jq -r '.items[] | select(.roleRef.name=="cluster-admin") | .metadata.name + " -> " + ([.subjects[]? | .kind + ":" + .name] | join(","))'

echo; echo "== Roles/ClusterRoles with wildcard verbs or resources"
kubectl get clusterroles,roles -A -o json | jq -r '.items[] | select(any(.rules[]?; (.verbs|index("*")) or (.resources|index("*")))) | .kind + "/" + (.metadata.namespace // "-") + "/" + .metadata.name'

echo; echo "== ServiceAccounts that can read secrets cluster-wide (spot check)"
for sa in $(kubectl get sa -A -o jsonpath='{range .items[*]}{.metadata.namespace}:{.metadata.name}{"\n"}{end}' | head -n 50); do
  ns="${sa%%:*}"; name="${sa##*:}"
  if kubectl auth can-i get secrets -A --as="system:serviceaccount:$ns:$name" >/dev/null 2>&1; then
    echo "$ns/$name can get secrets in all namespaces"
  fi
done
