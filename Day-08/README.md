# Day 08 — Kubernetes Control Plane & Node Architecture Deep Dive

**Date:** 2026-02-08

## Objective
Know every component, what it stores, and trace a `kubectl apply` from API request to a running container.

## Architecture deep-dive
```
kubectl ─HTTPS─► kube-apiserver ─► etcd (Raft, source of truth)
                     ▲   │ watch
   kube-scheduler ───┘   ├──► kube-controller-manager (Deployment/RS/Node/Endpoint controllers)
                         └──► cloud-controller-manager (LB, routes, node lifecycle)
 Node: kubelet ─► CRI (containerd/CRI-O) ─► runc/kata ;  CNI plugin (pod networking) ;  CSI (volumes) ;  kube-proxy (Service VIPs)
```
| Component | Role |
|---|---|
| `kube-apiserver` | Only component that talks to etcd; authn → authz (RBAC) → admission (mutating, validating) → persist |
| `etcd` | Consistent key-value store; quorum of 3/5; defragment & snapshot regularly |
| `kube-scheduler` | Filter (predicates) → Score (priorities) → Bind a Pod to a Node |
| `controller-manager` | Reconciliation loops: observed state → desired state |
| `kubelet` | Node agent; syncs PodSpecs, runs probes, reports status, manages cgroups |
| `kube-proxy` | Programs iptables/IPVS/nftables for Service ClusterIPs (Cilium can replace it with eBPF) |
| CRI | gRPC API kubelet → runtime (`containerd` → `runc`) |
| CNI | Pod IP assignment & routing (Calico, Cilium, AWS VPC CNI) |
| CSI | Volume provisioning/attach/mount drivers |

### Request lifecycle: `kubectl apply -f deploy.yaml`
1. kubectl → apiserver (TLS, client cert/OIDC) → RBAC → mutating webhooks → schema validation → validating webhooks → etcd write.
2. Deployment controller creates a ReplicaSet; ReplicaSet controller creates Pod objects (unscheduled, `nodeName` empty).
3. Scheduler watches unscheduled Pods, filters/scores nodes, writes a `Binding`.
4. kubelet on the chosen node sees the Pod, calls CRI `RunPodSandbox` (pause container + CNI ADD), pulls images, calls CSI for volumes, `CreateContainer`/`StartContainer`.
5. kubelet reports status; EndpointSlice controller adds the Pod IP once Ready; kube-proxy updates rules.

## Files
`kind-cluster.yaml` (multi-node lab), `kubeadm-config.yaml` (HA control plane), `kubelet-config.yaml`, `containerd-config.toml`, `etcd_backup.sh`, `trace_request_lifecycle.sh`

## CLI cheat-sheet
```bash
kubectl get --raw='/readyz?verbose'
kubectl get componentstatuses            # deprecated; prefer /readyz
kubectl -n kube-system get pods -o wide
kubectl get events -A --sort-by=.lastTimestamp
kubectl describe node <node> | sed -n '/Allocated resources/,$p'
crictl ps ; crictl pods ; crictl logs <id>
journalctl -u kubelet -f
ETCDCTL_API=3 etcdctl endpoint status --cluster -w table
```

## Real-world production use cases
1. **Disaster recovery drills** — restore etcd snapshot to a fresh control plane in <15 min.
2. **API server tuning** — `--max-requests-inflight`, priority & fairness for noisy controllers.
3. **Control plane SLOs** — alert on `apiserver_request_duration_seconds` p99 and `etcd_disk_wal_fsync_duration_seconds`.

## Security & performance trade-offs
- etcd holds all Secrets: enable encryption at rest (KMS provider) and restrict network access to 2379/2380.
- Large clusters: etcd latency is bounded by disk fsync; use dedicated SSD/NVMe.
- Stacked etcd (kubeadm default) is simpler; external etcd isolates failure domains.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Pod stuck `Pending` | `kubectl describe pod` → scheduler events (taints, resources, PVC) |
| Node `NotReady` | `journalctl -u kubelet`, CNI not initialised, disk pressure |
| `etcdserver: mvcc: database space exceeded` | compact + defrag, raise `--quota-backend-bytes` |
| `x509: certificate has expired` | `kubeadm certs check-expiration && kubeadm certs renew all` |
