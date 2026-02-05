#!/usr/bin/env bash
# Install a nightly 02:30 backup job (idempotent). Run once as the deploy user.
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
LINE="30 2 * * * cd $DIR && ./backup_volume.sh >> $DIR/backups/backup.log 2>&1"
( crontab -l 2>/dev/null | grep -vF "backup_volume.sh" ; echo "$LINE" ) | crontab -
echo "[*] Installed cron entry:"; crontab -l | grep backup_volume.sh
