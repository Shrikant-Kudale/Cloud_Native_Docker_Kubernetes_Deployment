#!/usr/bin/env bash
# Give containers their own LAN identity. Adjust PARENT/SUBNET/GATEWAY to your LAN.
set -euo pipefail
PARENT="${PARENT:-eth0}"
SUBNET="${SUBNET:-192.168.1.0/24}"
GATEWAY="${GATEWAY:-192.168.1.1}"
IP_RANGE="${IP_RANGE:-192.168.1.192/28}"

docker network create -d macvlan \
  --subnet "$SUBNET" --gateway "$GATEWAY" --ip-range "$IP_RANGE" \
  -o parent="$PARENT" lan-macvlan

docker run -d --rm --name legacy-app --network lan-macvlan --ip 192.168.1.200 nginx:alpine

# Host <-> macvlan containers need a sub-interface on the host
sudo ip link add macvlan-shim link "$PARENT" type macvlan mode bridge
sudo ip addr add 192.168.1.193/32 dev macvlan-shim
sudo ip link set macvlan-shim up
sudo ip route add 192.168.1.192/28 dev macvlan-shim

curl -sI http://192.168.1.200 | head -n 1
