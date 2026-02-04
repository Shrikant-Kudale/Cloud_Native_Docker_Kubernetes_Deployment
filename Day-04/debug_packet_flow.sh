#!/usr/bin/env bash
# Usage: ./debug_packet_flow.sh <container> <published-host-port>
set -euo pipefail
CTR="${1:?container name}"; PORT="${2:?host port}"
PID="$(docker inspect -f '{{.State.Pid}}' "$CTR")"
IP="$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}' "$CTR")"

echo "== 1. Container IP(s): $IP"
echo "== 2. DNAT rules for port $PORT"
sudo iptables -t nat -S DOCKER | grep -- "--dport $PORT" || echo "no DNAT rule (port not published?)"
echo "== 3. FORWARD chain (isolation / user rules)"
sudo iptables -S DOCKER-USER; sudo iptables -S DOCKER-ISOLATION-STAGE-1 | head
echo "== 4. Listening sockets inside netns"
sudo nsenter -t "$PID" -n ss -ltnp
echo "== 5. Bridge membership"
bridge link show | head
echo "== 6. Live capture (5 packets) on host side bridge"
sudo timeout 10 tcpdump -ni any -c 5 "tcp port $PORT" || true
echo "== 7. conntrack entries"
sudo conntrack -L 2>/dev/null | grep -E "dport=$PORT" | head || true
