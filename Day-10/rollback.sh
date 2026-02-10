#!/usr/bin/env bash
# Instant rollback runbook. Usage: ./rollback.sh <deployment> [namespace] [revision]
set -euo pipefail
DEPLOY="${1:?deployment}"; NS="${2:-default}"; REV="${3:-}"

echo "[*] History"; kubectl -n "$NS" rollout history deploy/"$DEPLOY"
if [[ -n "$REV" ]]; then
  kubectl -n "$NS" rollout undo deploy/"$DEPLOY" --to-revision="$REV"
else
  kubectl -n "$NS" rollout undo deploy/"$DEPLOY"
fi
kubectl -n "$NS" rollout status deploy/"$DEPLOY" --timeout=180s
kubectl -n "$NS" get deploy "$DEPLOY" -o jsonpath='{.spec.template.spec.containers[*].image}{"\n"}'
echo "[*] Rolled back. Capture evidence: kubectl -n $NS describe deploy/$DEPLOY > rollback-$(date +%s).txt"
