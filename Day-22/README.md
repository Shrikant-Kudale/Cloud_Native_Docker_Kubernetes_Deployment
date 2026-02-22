# Day 22 — GitOps Continuous Delivery with ArgoCD

**Date:** 2026-02-22

## Objective
Make Git the source of truth: ArgoCD reconciles cluster state to the repo, self-heals drift, orders deployments with sync waves and performs progressive delivery with Argo Rollouts.

## Architecture deep-dive
- **ArgoCD components:** API server/UI, repo-server (renders Helm/Kustomize/plain), application-controller (diff & sync loop), Redis, optional ApplicationSet controller, Dex/OIDC.
- **Application:** `source` (repo/path/revision) → `destination` (cluster/namespace); `syncPolicy.automated` with `prune` and `selfHeal`.
- **AppProject:** RBAC boundary — allowed repos, destinations, resource kinds.
- **ApplicationSet:** generators (list, cluster, git directories, matrix) stamp out many Applications (per env/cluster/tenant).
- **Sync waves & hooks:** annotation `argocd.argoproj.io/sync-wave: "N"` orders resources (CRDs → namespaces/config → DBs → apps); `PreSync`/`PostSync` hooks for migrations/smoke tests.
- **Drift detection:** continuous diff; `selfHeal` reverts manual `kubectl edit`; `ignoreDifferences` for HPA-managed replicas.
- **Argo Rollouts:** `Rollout` CRD replaces Deployment: canary/blue-green with steps, traffic routing (NGINX/Istio/Gateway API) and `AnalysisTemplate` (Prometheus SLO gates) for automated rollback.
- **Repo layout:** separate *app repo* (code, CI) from *config repo* (manifests); CI pushes image tag bumps to config repo.

## Files
`appproject.yaml`, `application.yaml`, `applicationset.yaml`, `sync-waves-example.yaml`, `rollout-canary.yaml`, `analysis-template.yaml`, `bootstrap_argocd.sh`

## CLI cheat-sheet
```bash
argocd login argocd.example.com --sso
argocd app list ; argocd app get shop-prod
argocd app diff shop-prod ; argocd app sync shop-prod --prune
argocd app rollback shop-prod <ID>
kubectl argo rollouts get rollout shop -w
kubectl argo rollouts promote shop ; kubectl argo rollouts abort shop
```

## Real-world production use cases
1. **Multi-cluster fleet** — ApplicationSet cluster generator installs the platform stack on every new cluster.
2. **Audit/compliance** — every change is a reviewed Git commit; rollback = `git revert`.
3. **Automated canary** — 10% → 30% → 60% → 100% gated by p99 latency and 5xx error rate.

## Security & performance trade-offs
- ArgoCD has broad cluster rights: lock down via AppProjects, SSO RBAC, and network access to the API server.
- Secrets can't live plainly in Git — use ESO/Sealed Secrets/SOPS.
- `prune: true` + wrong path = deleted resources; use `PruneLast` and sync windows for prod.
- Large monorepos slow the repo-server; use manifest-generate-paths annotations and webhooks.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| App `OutOfSync` forever | HPA/mutating webhook changes fields → `ignoreDifferences` |
| `ComparisonError` | repo-server render failure; `argocd app get --show-operation`, check Helm values |
| Sync stuck `Progressing` | health check of a CRD/Job; check wave ordering and hooks |
| Rollout paused | waiting on manual `promote` or failed AnalysisRun → inspect `kubectl argo rollouts get` |
