# Day 09 — Core Workloads: Pods, Multi-Container Patterns & ReplicaSets

**Date:** 2026-02-09

## Objective
Master the Pod as the unit of scheduling and the four canonical multi-container patterns.

## Architecture deep-dive
- A **Pod** = shared network namespace (one IP, localhost between containers), shared IPC, optional shared volumes, one scheduling unit. A hidden `pause` container holds the namespaces.
- **Init containers** run sequentially to completion before app containers start (wait-for-dependency, schema migration, config rendering).
- **Native sidecars** (K8s ≥1.29, GA 1.33): an init container with `restartPolicy: Always` starts before and outlives the app — correct lifecycle for log shippers/proxies in Jobs.
- **Patterns:**
  - **Sidecar** — extends the app (log shipper, config reloader, mesh proxy).
  - **Ambassador** — proxies outbound access (connection pooling to DB/cache, sharding).
  - **Adapter** — normalises output (metrics exporter converting app stats to Prometheus format).
  - **Init** — preparation before start.
- **ReplicaSet** keeps N identical Pods alive using label selectors; you rarely create one directly (Deployments own them).

## Files
`pod-sidecar-logshipper.yaml`, `pod-ambassador.yaml`, `pod-adapter.yaml`, `pod-init-container.yaml`, `replicaset.yaml`

## CLI cheat-sheet
```bash
kubectl apply -f pod-sidecar-logshipper.yaml
kubectl logs web-with-sidecar -c log-shipper -f
kubectl exec -it web-with-sidecar -c app -- sh
kubectl get pod web-with-sidecar -o jsonpath='{.status.initContainerStatuses[*].state}'
kubectl debug -it web-with-sidecar --image=busybox:1.36 --target=app
kubectl get rs -o wide ; kubectl scale rs frontend-rs --replicas=5
```

## Real-world production use cases
1. **Fluent Bit sidecar** shipping `/var/log/app/*.log` to Loki/Elasticsearch for apps that can't log to stdout.
2. **Envoy ambassador** for legacy apps needing connection pooling to a sharded Redis.
3. **Prometheus exporter adapter** for a legacy service exposing JSON status.

## Security & performance trade-offs
- All containers in a Pod share fate (scheduling, restart of Pod) and resources; size requests to the sum.
- Sidecars add memory overhead per replica — at 1,000 pods a 50 MiB proxy costs ~50 GiB.
- Shared `emptyDir` volumes can leak data across containers; use `readOnly` mounts on consumers.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `Init:CrashLoopBackOff` | `kubectl logs <pod> -c <init-container> --previous` |
| `Init:0/1` forever | dependency unreachable (DNS/NetworkPolicy); check the wait loop target |
| RS creates no pods | selector must match `template.metadata.labels` |
| Pod `ImagePullBackOff` | image name/tag, imagePullSecrets, node egress |
