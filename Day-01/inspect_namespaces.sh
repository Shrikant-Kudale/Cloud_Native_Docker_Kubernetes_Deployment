#!/usr/bin/env bash
# Inspect the namespaces of a running container and compare them with the host.
set -euo pipefail

NAME="${1:-ns-demo}"
if ! docker inspect "$NAME" >/dev/null 2>&1; then
  echo "[*] Starting demo container '$NAME'"
  docker run -d --name "$NAME" --hostname demo-host alpine:3.20 sleep 3600 >/dev/null
fi

PID="$(docker inspect -f '{{.State.Pid}}' "$NAME")"
echo "[*] Container '$NAME' host PID: $PID"
echo
printf '%-8s %-28s %-28s %s\n' NS HOST CONTAINER ISOLATED
for ns in pid net mnt uts ipc user cgroup; do
  h="$(readlink /proc/1/ns/$ns)"
  c="$(sudo readlink /proc/$PID/ns/$ns)"
  [[ "$h" == "$c" ]] && iso="no (shared)" || iso="yes"
  printf '%-8s %-28s %-28s %s\n' "$ns" "$h" "$c" "$iso"
done

echo; echo "[*] Hostname inside UTS ns:"; sudo nsenter -t "$PID" -u hostname
echo; echo "[*] Process tree inside PID ns:"; sudo nsenter -t "$PID" -p -m ps -ef
echo; echo "[*] Interfaces inside NET ns:"; sudo nsenter -t "$PID" -n ip -br addr
echo; echo "[*] veth peer on the host:"; ip -br link | grep -E 'veth|docker0' || true
echo; echo "[*] Capabilities of PID 1 in the container:"; sudo grep Cap /proc/$PID/status
echo; echo "[*] cgroup path:"; cat /proc/$PID/cgroup
