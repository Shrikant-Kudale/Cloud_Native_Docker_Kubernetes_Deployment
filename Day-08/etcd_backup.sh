#!/usr/bin/env bash
# Snapshot etcd on a kubeadm control-plane node and verify it.
set -euo pipefail
BACKUP_DIR="${BACKUP_DIR:-/var/backups/etcd}"
TS="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"

export ETCDCTL_API=3
ETCDCTL_OPTS=(--endpoints=https://127.0.0.1:2379
  --cacert=/etc/kubernetes/pki/etcd/ca.crt
  --cert=/etc/kubernetes/pki/etcd/server.crt
  --key=/etc/kubernetes/pki/etcd/server.key)

etcdctl "${ETCDCTL_OPTS[@]}" snapshot save "$BACKUP_DIR/etcd-$TS.db"
etcdctl snapshot status "$BACKUP_DIR/etcd-$TS.db" -w table
find "$BACKUP_DIR" -name 'etcd-*.db' -mtime +14 -delete
echo "[*] Snapshot saved: $BACKUP_DIR/etcd-$TS.db"
cat <<'EOT'
Restore outline:
  1. systemctl stop kubelet; move /etc/kubernetes/manifests/*.yaml away
  2. etcdutl snapshot restore <snap> --data-dir /var/lib/etcd-restore
  3. point etcd static pod hostPath to /var/lib/etcd-restore; restore manifests; start kubelet
EOT
