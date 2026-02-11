# Day 11 — Kubernetes Services, CoreDNS & EndpointSlices

**Date:** 2026-02-11

## Objective
Understand how stable virtual IPs and DNS names front ephemeral Pods, and choose the correct Service type.

## Architecture deep-dive
| Type | Behaviour | Typical use |
|---|---|---|
| `ClusterIP` | Virtual IP reachable only in-cluster (kube-proxy iptables/IPVS or eBPF DNAT) | internal microservices |
| `NodePort` | ClusterIP + port 30000-32767 on every node | on-prem/dev, behind external LB |
| `LoadBalancer` | NodePort + cloud LB provisioned by cloud-controller-manager | public endpoints |
| `ExternalName` | CNAME to an external DNS name, no proxying | alias to SaaS / legacy DB |
| Headless (`clusterIP: None`) | No VIP; DNS returns Pod IPs (A records), SRV per named port | StatefulSets, client-side LB, gRPC |

- **EndpointSlices** replaced the monolithic Endpoints object (max 100 endpoints/slice) so large Services scale; the control plane only updates changed slices.
- **CoreDNS** answers `<svc>.<ns>.svc.cluster.local`; Pod DNS config uses `search` domains and `ndots:5` (causes extra lookups for external names — mitigate with trailing dot or `dnsConfig`).
- **Traffic policy:** `externalTrafficPolicy: Local` preserves client IP and avoids a hop; `internalTrafficPolicy: Local` and topology-aware routing (`trafficDistribution: PreferClose`) cut cross-AZ cost.
- **Session affinity:** `sessionAffinity: ClientIP` for sticky behaviour.

## Files
`services.yaml`, `headless-statefulset.yaml`, `externalname.yaml`, `endpointslice-manual.yaml`, `coredns-configmap.yaml`, `dns-debug-pod.yaml`

## CLI cheat-sheet
```bash
kubectl get svc,endpointslices -o wide
kubectl run -it --rm dns --image=nicolaka/netshoot --restart=Never -- dig +short orders.shop.svc.cluster.local
kubectl exec dns-debug -- nslookup kubernetes.default
kubectl exec dns-debug -- cat /etc/resolv.conf
kubectl -n kube-system logs -l k8s-app=kube-dns --tail=50
kubectl port-forward svc/orders 8080:80
```

## Real-world production use cases
1. **StatefulSet discovery** — `pg-0.pg-headless.db.svc` for primary/replica addressing.
2. **Cloud cost** — topology-aware routing keeps traffic in-AZ, saving inter-AZ data charges.
3. **Migration shim** — `ExternalName` lets apps use `payments.internal` while moving from SaaS to in-cluster.

## Security & performance trade-offs
- `ndots:5` can multiply DNS queries 5×; deploy NodeLocal DNSCache for high-QPS clusters.
- `LoadBalancer` per service is costly; consolidate behind Ingress/Gateway.
- `NodePort` exposes every node; restrict with security groups.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Service has no endpoints | selector/labels mismatch or Pods not Ready (`kubectl get endpointslices`) |
| `NXDOMAIN` | wrong namespace in FQDN; CoreDNS Pods unhealthy |
| Intermittent 5-s DNS delays | conntrack race / ndots; enable NodeLocal DNSCache |
| LB stuck `<pending>` | no cloud controller / quota / subnet tags |
