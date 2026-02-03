#!/usr/bin/env bash
# Build all variants and print a size comparison table.
set -euo pipefail
export DOCKER_BUILDKIT=1

docker build -q -f Dockerfile.fat -t hello:fat . >/dev/null
docker build -q -f Dockerfile     -t hello:scratch . >/dev/null
docker build -q -f Dockerfile.distroless-python -t py:distroless . >/dev/null

printf '%-18s %s\n' IMAGE SIZE
for img in hello:fat hello:scratch py:distroless; do
  size=$(docker image inspect "$img" --format '{{.Size}}')
  printf '%-18s %6.1f MB\n' "$img" "$(echo "$size/1048576" | bc -l)"
done

echo; echo "[*] Trivy summary (HIGH,CRITICAL)"
for img in hello:fat hello:scratch py:distroless; do
  echo "== $img"; trivy image --quiet --severity HIGH,CRITICAL --ignore-unfixed "$img" | tail -n 5 || true
done
