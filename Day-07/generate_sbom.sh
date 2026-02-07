#!/usr/bin/env bash
# Generate SBOMs (SPDX + CycloneDX), then scan them. Requires: syft, grype.
set -euo pipefail
IMAGE="${1:-hardened-app:1.0}"
OUT="${OUT:-sbom}"
mkdir -p "$OUT"

syft "$IMAGE" -o spdx-json="$OUT/sbom.spdx.json" -o cyclonedx-json="$OUT/sbom.cdx.json" -o table
echo "[*] Packages: $(jq '.packages | length' "$OUT/sbom.spdx.json")"

grype "sbom:$OUT/sbom.spdx.json" --fail-on high -o table || { echo "[!] High/Critical vulnerabilities found"; exit 1; }
echo "[*] SBOM + scan OK"
# Attach SBOM as an attestation:
#   cosign attest --yes --predicate $OUT/sbom.spdx.json --type spdxjson <image@digest>
