#!/usr/bin/env bash
# Watch the control-plane lifecycle of a Deployment in real time.
set -euo pipefail
NS=lifecycle-demo
kubectl create ns "$NS" --dry-run=client -o yaml | kubectl apply -f -

echo "[*] Verbose API calls (-v=8 shows authn/authz round trips)"
kubectl -v=6 -n "$NS" create deployment nginx --image=nginx:1.27 --replicas=2 2>&1 | grep -E 'POST|GET' | head

echo "[*] Ownership chain"
sleep 3
kubectl -n "$NS" get deploy,rs,pods -o custom-columns=KIND:.kind,NAME:.metadata.name,OWNER:.metadata.ownerReferences[0].name

echo "[*] Events (scheduler -> kubelet -> containerd)"
kubectl -n "$NS" get events --sort-by=.lastTimestamp -o custom-columns=TIME:.lastTimestamp,REASON:.reason,FROM:.source.component,MSG:.message

echo "[*] Scheduled node and CRI view"
NODE="$(kubectl -n "$NS" get pod -l app=nginx -o jsonpath='{.items[0].spec.nodeName}')"
echo "pod scheduled on: $NODE (run 'crictl ps' there to see the sandbox + container)"

echo "[*] Audit what the apiserver stored"
kubectl get --raw "/apis/apps/v1/namespaces/$NS/deployments/nginx" | jq '.metadata | {uid, generation, resourceVersion}'
kubectl delete ns "$NS" --wait=false
