#!/usr/bin/env bash
# Sign an image by digest with Cosign (keyless in CI, key-based locally).
set -euo pipefail
IMAGE="${1:?registry/repo:tag}"
DIGEST="$(docker buildx imagetools inspect "$IMAGE" --format '{{json .Manifest.Digest}}' | tr -d '"')"
REF="${IMAGE%%:*}@${DIGEST}"

if [[ -n "${COSIGN_KEY:-}" ]]; then
  cosign sign --yes --key "$COSIGN_KEY" "$REF"
else
  # Keyless: uses OIDC identity (GitHub Actions: permissions id-token: write)
  cosign sign --yes "$REF"
fi

cosign attest --yes --type spdxjson --predicate sbom/sbom.spdx.json "$REF"
echo "[*] Signed and attested $REF"
