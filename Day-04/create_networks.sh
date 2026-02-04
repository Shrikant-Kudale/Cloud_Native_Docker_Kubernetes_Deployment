#!/usr/bin/env bash
# Create one network per driver and show how each behaves.
set -euo pipefail

docker network create --driver bridge --subnet 10.10.0.0/24 --gateway 10.10.0.1 \
  --opt com.docker.network.bridge.name=br-lab lab-bridge || true

# Overlay requires Swarm mode
if [[ "$(docker info --format '{{.Swarm.LocalNodeState}}')" != "active" ]]; then
  echo "[*] Initialising single-node swarm for overlay demo"
  docker swarm init --advertise-addr 127.0.0.1 >/dev/null 2>&1 || true
fi
docker network create --driver overlay --attachable --opt encrypted lab-overlay || true

echo "[*] Embedded DNS demo"
docker run -d --rm --name web1 --network lab-bridge --network-alias web nginx:alpine >/dev/null
docker run -d --rm --name web2 --network lab-bridge --network-alias web nginx:alpine >/dev/null
docker run --rm --network lab-bridge nicolaka/netshoot dig +short web   # round-robin A records

echo "[*] Host networking: container shares host netns"
docker run --rm --network host alpine ip -br addr | head -n 5

docker rm -f web1 web2 >/dev/null 2>&1 || true
