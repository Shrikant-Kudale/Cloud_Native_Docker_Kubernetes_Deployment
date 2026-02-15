# Day 15 — Jobs, CronJobs & DaemonSets for Cluster Operations

**Date:** 2026-02-15

## Objective
Run finite batch work (Jobs), scheduled work (CronJobs) and per-node agents (DaemonSets).

## Architecture deep-dive
- **Job:** runs Pods to completion. Key fields: `completions`, `parallelism`, `backoffLimit`, `activeDeadlineSeconds`, `ttlSecondsAfterFinished`, `completionMode: Indexed` (each Pod gets `JOB_COMPLETION_INDEX` for sharding), `podFailurePolicy` (fail fast on non-retriable exit codes).
- **CronJob:** creates Jobs on a cron schedule; `concurrencyPolicy` (Allow/Forbid/Replace), `startingDeadlineSeconds`, `successfulJobsHistoryLimit`, `timeZone`.
- **DaemonSet:** one Pod per (matching) node — log collectors, node exporters, CNI/CSI agents. Rolling updates via `updateStrategy.rollingUpdate.maxUnavailable`. Needs tolerations to run on tainted nodes.
- `restartPolicy` must be `OnFailure` or `Never` for Jobs.

## Files
`job-etl.yaml`, `job-indexed-parallel.yaml`, `cronjob-pg-backup.yaml`, `daemonset-node-exporter.yaml`

## CLI cheat-sheet
```bash
kubectl create job manual-run --from=cronjob/pg-backup
kubectl get jobs,cronjobs ; kubectl logs job/etl-batch
kubectl patch cronjob pg-backup -p '{"spec":{"suspend":true}}'
kubectl rollout status ds/node-exporter ; kubectl get ds -o wide
kubectl wait --for=condition=complete job/etl-batch --timeout=600s
```

## Real-world production use cases
1. **Nightly ETL** from OLTP to a warehouse with parallel shards.
2. **Backups** to S3 with `Forbid` concurrency to avoid overlapping dumps.
3. **Node agents** — Fluent Bit, node-exporter, security sensors (Falco).

## Security & performance trade-offs
- Missed schedules: CronJob skips runs if the controller is down > `startingDeadlineSeconds`; >100 missed runs stops scheduling.
- DaemonSets consume resources on every node — request modestly and set `priorityClassName: system-node-critical` only when justified.
- `hostPath`/`hostNetwork` in agents expands blast radius; mount read-only.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Job `BackoffLimitExceeded` | `kubectl logs` of failed Pods; raise limit only if transient |
| CronJob never fires | check `suspend`, schedule/timeZone, `kubectl describe cronjob` events |
| DaemonSet missing on some nodes | taints without tolerations, nodeSelector, resource pressure |
| Completed Pods pile up | set `ttlSecondsAfterFinished` and history limits |
