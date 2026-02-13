#!/usr/bin/env bash
# Encrypt a secret for Git using Sealed Secrets. Usage: ./seal_secret.sh <namespace> <name> key=value [key=value...]
set -euo pipefail
NS="${1:?namespace}"; NAME="${2:?name}"; shift 2
ARGS=()
for kv in "$@"; do ARGS+=(--from-literal="$kv"); done

kubectl create secret generic "$NAME" -n "$NS" "${ARGS[@]}" --dry-run=client -o yaml \
 | kubeseal --controller-name sealed-secrets --controller-namespace kube-system \
            --scope strict --format yaml > "${NAME}-sealed.yaml"
echo "[*] Wrote ${NAME}-sealed.yaml (safe to commit)"
