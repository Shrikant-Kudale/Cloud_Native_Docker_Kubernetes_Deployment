# Day 16 — Resource Management, QoS Classes, Probes & PodDisruptionBudgets

**Date:** 2026-02-16

## Objective
Size workloads correctly, understand eviction order, configure the three probes and protect availability during voluntary disruptions.

## Architecture deep-dive
- **requests** drive scheduling (and CPU shares); **limits** are enforced by cgroups: CPU limit → *throttling* (CFS quota), memory limit → *OOMKill*.
- **QoS classes** (set automatically):
  - **Guaranteed:** requests == limits for every container (CPU & memory). Last to be evicted, can use static CPU manager.
  - **Burstable:** at least one request/limit set, not equal. Evicted next, by usage over requests.
  - **BestEffort:** nothing set. First to be evicted. Never use in production.
- **Probes:** `startupProbe` (slow boot; disables others until success), `livenessProbe` (restart if deadlocked), `readinessProbe` (remove from Service endpoints). Liveness must not depend on downstream services.
- **PodDisruptionBudget:** limits *voluntary* disruptions (drain, upgrades, Karpenter consolidation): `minAvailable` or `maxUnavailable`. Doesn't protect against node crashes.
- **LimitRange** sets namespace defaults/min/max; **ResourceQuota** caps namespace totals.

## Files
`qos-classes.yaml`, `probes-deployment.yaml`, `pdb.yaml`, `limitrange-quota.yaml`

## CLI cheat-sheet
```bash
kubectl get pod -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass
kubectl top pods --containers ; kubectl top nodes
kubectl describe node | grep -A8 'Allocated resources'
kubectl get pdb ; kubectl drain node-1 --ignore-daemonsets --delete-emptydir-data
kubectl describe quota -n team-a
```

## Real-world production use cases
1. **Latency-critical APIs** run Guaranteed with CPU limits removed or generous (avoids throttling) and memory request == limit.
2. **Rolling node upgrades** blocked by PDB `minAvailable: 2` until replacements are Ready.
3. **JVM apps** use `startupProbe` to accommodate 60-90 s warm-up.

## Security & performance trade-offs
- CPU limits cause throttling even on idle nodes; many teams set CPU requests only and keep memory limits.
- Over-aggressive liveness probes cause restart storms under load.
- A PDB with `minAvailable` equal to replicas blocks drains forever.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `OOMKilled` (exit 137) | raise memory limit, check heap config, look for leaks |
| Slow under load, low CPU use | `container_cpu_cfs_throttled_periods_total`; raise/remove CPU limit |
| Pod `Evicted` | node pressure; set requests; check `kubectl describe node` conditions |
| Drain hangs | PDB too strict or pod not Ready; `kubectl get pdb` `ALLOWED DISRUPTIONS` = 0 |
