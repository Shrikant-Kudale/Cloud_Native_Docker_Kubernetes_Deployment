# Day 28 — Capstone: Production E-Commerce Microservices Platform

**Date:** 2026-02-28

## Objective
Combine every sprint topic into one platform: four containerized microservices, PostgreSQL & Redis StatefulSets, Kustomize and Helm deployment paths, HPA, default-deny NetworkPolicies, Prometheus alerts and a FinOps guide.

## Architecture
```
Internet ─► Gateway API / Ingress (TLS) ─► gateway (edge API, auth, rate-limit)
                                             ├─► orders ──► postgres (StatefulSet) ; redis (cache/queue)
                                             │       └─► inventory (stock reservation) ──► postgres
                                             └─► notifications ◄── redis stream (order events) ──► email/SMS provider
```
| Service | Role | Port | State |
|---|---|---|---|
| `gateway` | public API, request routing, aggregation | 8080 | stateless |
| `orders` | order lifecycle, publishes `order.created` to Redis stream | 8080 | PostgreSQL |
| `inventory` | stock levels, reservations | 8080 | PostgreSQL + Redis cache |
| `notifications` | consumes events, sends emails/SMS (simulated) | 8080 | Redis stream consumer group |

Design choices linking back to the sprint:
- **Images (Days 2-3, 7):** multi-stage, non-root, read-only rootfs, pinned versions, signed in CI (Day 27).
- **Workloads (Days 9-16):** Deployments with probes, PDBs, resource requests; StatefulSets for data tiers.
- **Config/secrets (Day 13):** ConfigMaps + Secrets (swap for ExternalSecrets in prod).
- **Scheduling (Day 17):** zone topology spread, anti-affinity for databases.
- **Autoscaling (Day 18):** HPA on CPU for stateless tiers.
- **Security (Day 19):** PSS `restricted`, default-deny NetworkPolicies, dedicated ServiceAccounts.
- **Packaging (Days 20-22):** Kustomize overlays and a Helm chart (`helm/ecommerce`) that both deploy the same topology; ArgoCD-ready.
- **Observability (Day 24):** `/metrics` RED metrics, PrometheusRule alerts.

## Files
`docker-compose.yml` (local run), `services/*/{Dockerfile,main.py,requirements.txt}`, `k8s/base/*`, `k8s/overlays/{dev,prod}`, `helm/ecommerce/*`, `monitoring/prometheus-alerts.yaml`, `FINOPS.md`, `smoke_test.sh`

## CLI cheat-sheet
```bash
docker compose up --build                       # local stack
kubectl apply -k k8s/overlays/dev               # Kustomize path
helm upgrade --install shop helm/ecommerce -n shop --create-namespace -f helm/ecommerce/values.yaml   # Helm path
kubectl -n shop get pods,svc,hpa,pdb,networkpolicy
kubectl -n shop port-forward svc/gateway 8080:80 && ./smoke_test.sh http://localhost:8080
kubectl -n shop top pods
```

## Real-world production use cases
1. **Black-Friday readiness** — HPA + pre-scaled min replicas + PDBs + load tests.
2. **Zero-trust segmentation** — only `gateway → orders → inventory/db` paths exist.
3. **Cost governance** — requests right-sized from VPA recommendations; spot for stateless tiers.

## Security & performance trade-offs
- Hand-rolled Postgres StatefulSet is for learning; use CloudNativePG/RDS in production.
- Synchronous orders→inventory calls couple availability: add timeouts, retries with budgets, and idempotency keys (or move to async sagas).
- Redis streams give at-least-once delivery: consumers must be idempotent.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Orders 5xx, inventory timeouts | NetworkPolicy missing orders→inventory; check `kubectl exec ... curl` |
| Postgres pod Pending | PVC/StorageClass; zone mismatch |
| Notifications silent | consumer group lag: `XINFO GROUPS order-events`; check Redis connectivity |
| HPA not scaling | metrics-server and CPU requests set? |
