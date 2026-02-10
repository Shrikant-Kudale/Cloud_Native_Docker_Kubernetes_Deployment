# Day 10 — Deployments & Zero-Downtime Release Strategies

**Date:** 2026-02-10

## Objective
Release safely: tune RollingUpdate, switch Blue/Green via Service selectors, split Canary traffic, and roll back in seconds.

## Architecture deep-dive
- **Deployment → ReplicaSet(s) → Pods.** Each template change creates a new ReplicaSet; old ones are kept (`revisionHistoryLimit`) for rollback.
- **RollingUpdate:** `maxSurge` (extra Pods above desired) and `maxUnavailable` (Pods allowed down). `maxSurge: 25%, maxUnavailable: 0` = zero capacity loss but needs spare capacity.
- **Zero-downtime checklist:** readinessProbe, `preStop` sleep (endpoint propagation), `terminationGracePeriodSeconds`, PodDisruptionBudget, `minReadySeconds`, `progressDeadlineSeconds`.
- **Blue/Green:** two full Deployments (`version: blue|green`); a Service selector flips instantly. Costs 2× capacity, enables instant rollback.
- **Canary:** (a) replica-ratio via two Deployments behind one Service (coarse), (b) NGINX Ingress canary annotations (weight/header), (c) Gateway API weighted `backendRefs`, (d) Argo Rollouts/Flagger (Day 22/23).

## Files
`deployment-rolling.yaml`, `blue-green/` (blue, green, service, switch script), `canary/` (stable, canary, ingress canary), `rollback.sh`

## CLI cheat-sheet
```bash
kubectl set image deploy/web web=ghcr.io/acme/web:1.1.0
kubectl rollout status deploy/web --timeout=180s
kubectl rollout history deploy/web --revision=2
kubectl rollout undo deploy/web            # previous revision
kubectl rollout undo deploy/web --to-revision=1
kubectl rollout pause deploy/web ; kubectl rollout resume deploy/web
kubectl patch svc web -p '{"spec":{"selector":{"app":"web","version":"green"}}}'
```

## Real-world production use cases
1. **Retail checkout** — blue/green during peak season: instant rollback if conversion drops.
2. **SaaS API** — 5% canary for 30 min with SLO gate before 100%.
3. **Database-coupled releases** — expand/contract migrations so old and new versions coexist.

## Security & performance trade-offs
- Blue/green doubles cost and complicates DB schema changes.
- Canary by replica ratio can't do <1/N granularity; use weights at L7.
- Aggressive `maxUnavailable` speeds rollouts but risks capacity dips; always pair with PDBs.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Rollout stuck at N/M updated | `kubectl rollout status`, `describe rs` — readiness failing or quota exhausted |
| 502s during rollout | add `preStop: sleep 10` and readinessProbe; verify graceful shutdown handles SIGTERM |
| `ProgressDeadlineExceeded` | `rollout undo`; inspect events, image pull, probes |
| Canary receives 0 traffic | check `canary: "true"` annotation and that stable Ingress exists with same host/path |
