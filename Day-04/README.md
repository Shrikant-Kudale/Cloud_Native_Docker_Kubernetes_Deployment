# Day 04 — Docker Networking: Bridge, Host, Overlay, Macvlan & DNS

**Date:** 2026-02-04

## Objective
Choose the right network driver, use embedded DNS for service discovery, and debug packet flow with `iptables`/`conntrack`.

## Architecture deep-dive
| Driver | How it works | Use when |
|---|---|---|
| `bridge` (default `docker0`) | veth pair → Linux bridge → NAT (MASQUERADE) | single host, legacy; no name-based DNS |
| user-defined `bridge` | same, plus **embedded DNS (127.0.0.11)**, per-network isolation | default choice for Compose |
| `host` | shares host netns | max throughput, no port mapping, no isolation |
| `overlay` | VXLAN (UDP 4789) across hosts (Swarm) | multi-host without Kubernetes |
| `macvlan` | container gets its own MAC/IP on the LAN | legacy apps needing L2 presence |
| `none` | loopback only | air-gapped batch jobs |

- **EXPOSE vs publish:** `EXPOSE` is metadata. `-p 8080:80` creates a DNAT rule in the `DOCKER` iptables chain.
- **Service discovery:** containers on the same user-defined network resolve each other by name or `--network-alias`.
- **Packet flow (published port):** client → `PREROUTING` (DNAT) → `FORWARD` → `docker0/br-xxx` → veth → container; reply path uses conntrack and `POSTROUTING` MASQUERADE.

## Files
`docker-compose.yml` (frontend/backend/db tiers), `create_networks.sh`, `macvlan_setup.sh`, `debug_packet_flow.sh`

## CLI cheat-sheet
```bash
docker network create --driver bridge --subnet 172.30.0.0/24 appnet
docker network inspect appnet
docker run --rm --network appnet nicolaka/netshoot dig api
sudo iptables -t nat -L DOCKER -n -v
sudo conntrack -L | grep 8080
sudo nsenter -t $(docker inspect -f '{{.State.Pid}}' api) -n ss -tulpn
docker network connect --alias db-primary backend postgres
```

## Real-world production use cases
1. **Tier isolation** — DB only reachable from the `backend` network, never from the edge network.
2. **Legacy appliance integration** — macvlan gives a container a routable LAN IP for SNMP/UDP broadcast tools.
3. **Local parity with K8s** — aliases mimic Service names.

## Security & performance trade-offs
- `host` networking removes NAT overhead (~5–10% throughput gain) but loses isolation and port-conflict protection.
- Published ports bypass UFW/firewalld by writing iptables directly: bind to `127.0.0.1:` explicitly.
- Overlay encryption (`--opt encrypted`) adds IPsec CPU overhead.
- macvlan: host cannot talk to its own macvlan containers without a macvlan sub-interface.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `could not resolve host: db` | containers must share a *user-defined* network; default bridge has no DNS |
| Port published but unreachable | `ss -ltnp`, check app binds `0.0.0.0` not `127.0.0.1` |
| Random DNS timeouts | check `/etc/resolv.conf` upstream, `--dns 1.1.1.1`, MTU mismatch on VPN |
| Overlapping subnets with VPN | set `default-address-pools` in `/etc/docker/daemon.json` |
