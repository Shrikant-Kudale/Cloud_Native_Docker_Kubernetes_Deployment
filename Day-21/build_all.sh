#!/usr/bin/env bash
# Render and validate every overlay (CI-friendly).
set -euo pipefail
for env in dev staging prod; do
  echo "== overlays/$env"
  kubectl kustomize "overlays/$env" > "/tmp/shop-$env.yaml"
  kubeconform -strict -ignore-missing-schemas -summary "/tmp/shop-$env.yaml"
done
echo "== Diff staging vs prod images"
diff <(grep 'image:' /tmp/shop-staging.yaml) <(grep 'image:' /tmp/shop-prod.yaml) || true
