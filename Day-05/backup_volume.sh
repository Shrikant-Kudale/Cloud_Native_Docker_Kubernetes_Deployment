#!/usr/bin/env bash
# Logical (pg_dump) + physical (tar) backup of the postgres volume with retention.
set -euo pipefail
VOLUME="${VOLUME:-storage-demo_pgdata}"
DEST="${DEST:-./backups}"
KEEP_DAYS="${KEEP_DAYS:-7}"
TS="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$DEST"

echo "[*] Logical dump"
docker exec storage-demo-postgres-1 pg_dump -U app -d appdb -Fc > "$DEST/appdb-$TS.dump"

echo "[*] Physical snapshot of volume $VOLUME (stop writers first for consistency)"
docker run --rm -v "$VOLUME":/data:ro -v "$(cd "$DEST" && pwd)":/backup alpine:3.20 \
  tar czf "/backup/volume-$TS.tgz" -C /data .

sha256sum "$DEST"/*-"$TS".* > "$DEST/SHA256SUMS-$TS"
find "$DEST" -type f -mtime +"$KEEP_DAYS" -delete
echo "[*] Done: $(ls -1 "$DEST" | wc -l) files retained"
# Optional offsite: aws s3 sync "$DEST" s3://my-backups/docker-volumes/ --sse AES256
