#!/usr/bin/env bash
# Build an OverlayFS mount by hand to see how image layers + a writable layer work.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root"; exit 1; }

BASE=/tmp/overlay-demo
rm -rf "$BASE"; mkdir -p "$BASE"/{lower1,lower2,upper,work,merged}

echo "from base image layer"   > "$BASE/lower1/os-release.txt"
echo "app dependency layer"    > "$BASE/lower2/deps.txt"
echo "original config"         > "$BASE/lower1/app.conf"

# lowerdir: left-most is the TOP lower layer
mount -t overlay overlay \
  -o lowerdir="$BASE/lower2:$BASE/lower1",upperdir="$BASE/upper",workdir="$BASE/work" \
  "$BASE/merged"

echo "[*] Merged view:"; ls -l "$BASE/merged"

echo "[*] Copy-on-write: modify app.conf"
echo "patched config" > "$BASE/merged/app.conf"
echo "  lower1/app.conf : $(cat $BASE/lower1/app.conf)"
echo "  upper/app.conf  : $(cat $BASE/upper/app.conf)"

echo "[*] Whiteout: delete deps.txt"
rm "$BASE/merged/deps.txt"
ls -l "$BASE/upper"          # shows a character device 0/0 = whiteout

umount "$BASE/merged"
echo "[*] Compare with Docker:"; echo "    docker inspect <ctr> -f '{{json .GraphDriver.Data}}'"
