#!/usr/bin/env bash
# Restore a tar.gz backup into a (new) volume.  Usage: ./restore_volume.sh backups/volume-XXXX.tgz [volume]
set -euo pipefail
ARCHIVE="${1:?archive path}"
VOLUME="${2:-storage-demo_pgdata_restored}"

docker volume create "$VOLUME" >/dev/null
docker run --rm -v "$VOLUME":/data -v "$(cd "$(dirname "$ARCHIVE")" && pwd)":/backup:ro alpine:3.20 \
  sh -c "cd /data && tar xzf /backup/$(basename "$ARCHIVE") && chown -R 70:70 /data"
echo "[*] Restored into $VOLUME. Start a test instance:"
echo "    docker run --rm -e POSTGRES_PASSWORD=x -v $VOLUME:/var/lib/postgresql/data -e PGDATA=/var/lib/postgresql/data/pgdata postgres:16-alpine"
