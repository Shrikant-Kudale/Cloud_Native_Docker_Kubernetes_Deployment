#!/usr/bin/env bash
# Usage: promote_image.sh <staging|prod> <image-name> <sha256:digest>
set -euo pipefail
ENV="${1:?env}"; IMAGE="${2:?image}"; DIGEST="${3:?digest}"
DIR="deploy/overlays/${ENV}"
[[ -d "$DIR" ]] || { echo "no overlay $DIR"; exit 1; }

cd "$DIR"
# Pin by digest: immutable, verifiable with cosign
kustomize edit set image "${IMAGE}=${IMAGE}@${DIGEST}"
echo "[*] ${ENV} now pins ${IMAGE}@${DIGEST}"
