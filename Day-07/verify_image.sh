#!/usr/bin/env bash
set -euo pipefail
IMAGE="${1:?image ref}"
ISSUER="${ISSUER:-https://token.actions.githubusercontent.com}"
IDENTITY="${IDENTITY:-https://github.com/acme/hardened-app/.github/workflows/release.yml@refs/heads/main}"

cosign verify "$IMAGE" --certificate-identity "$IDENTITY" --certificate-oidc-issuer "$ISSUER" | jq .
cosign verify-attestation "$IMAGE" --type spdxjson --certificate-identity "$IDENTITY" --certificate-oidc-issuer "$ISSUER" >/dev/null
echo "[*] Signature and SBOM attestation verified"
