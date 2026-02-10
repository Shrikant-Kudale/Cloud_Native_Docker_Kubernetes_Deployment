#!/usr/bin/env bash
# Usage: ./switch.sh green|blue
set -euo pipefail
TARGET="${1:?green|blue}"
kubectl rollout status deploy/shop-"$TARGET" --timeout=180s
kubectl run smoke --rm -i --restart=Never --image=curlimages/curl:8.11.1 -- \
  curl -fsS "http://shop-preview/healthz" >/dev/null
kubectl patch svc shop -p "{\"spec\":{\"selector\":{\"app\":\"shop\",\"version\":\"$TARGET\"}}}"
echo "[*] Traffic now routed to $TARGET. Old color kept warm for instant rollback."
