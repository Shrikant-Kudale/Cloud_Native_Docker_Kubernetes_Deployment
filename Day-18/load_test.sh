#!/usr/bin/env bash
# Generate CPU load to watch the HPA react. Run in a separate terminal: kubectl get hpa web -w
set -euo pipefail
SVC="${1:-http://web.default.svc.cluster.local}"
kubectl run load-gen --rm -i --tty --restart=Never --image=busybox:1.36 -- \
  /bin/sh -c "while true; do wget -q -O- $SVC >/dev/null; done"
