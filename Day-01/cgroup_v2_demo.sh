#!/usr/bin/env bash
# Manually create a cgroup v2 group and apply memory / cpu / pids limits.
# Run on a lab VM as root. Requires cgroup v2 (unified hierarchy).
set -euo pipefail

[[ "$(stat -fc %T /sys/fs/cgroup)" == "cgroup2fs" ]] || { echo "cgroup v2 not mounted"; exit 1; }
[[ $EUID -eq 0 ]] || { echo "run as root"; exit 1; }

CG=/sys/fs/cgroup/day01-demo
echo "+cpu +memory +pids" > /sys/fs/cgroup/cgroup.subtree_control
mkdir -p "$CG"

echo "64M"          > "$CG/memory.max"      # hard limit -> OOM kill
echo "48M"          > "$CG/memory.high"     # soft limit -> reclaim + throttle
echo "50000 100000" > "$CG/cpu.max"         # 50% of one CPU
echo "32"           > "$CG/pids.max"        # fork-bomb protection

echo "[*] Limits:"; for f in memory.max memory.high cpu.max pids.max; do printf '%-12s %s\n' "$f" "$(cat $CG/$f)"; done

echo "[*] Running a 200MB allocator inside the cgroup (expect OOM kill)"
bash -c "echo \$\$ > $CG/cgroup.procs; python3 -c 'b=bytearray(200*1024*1024); print(len(b))'" || true

echo "[*] memory.events:"; cat "$CG/memory.events"
echo "[*] cpu.stat (look at nr_throttled):"; cat "$CG/cpu.stat"

rmdir "$CG" && echo "[*] cleaned up"
