# Day 18 — Autoscaling: HPA, VPA, KEDA & Cluster Autoscaler / Karpenter

**Date:** 2026-02-18

## Objective
Scale Pods on resource and event signals, right-size requests, and provision nodes just-in-time.

## Architecture deep-dive
- **HPA (autoscaling/v2):** `desired = ceil(current × currentMetric / targetMetric)`; supports Resource, Pods, Object, External metrics; `behavior` controls stabilization windows and scale rates. Requires metrics-server (CPU/mem) or an adapter (Prometheus Adapter / KEDA).
- **VPA:** recommender/updater/admission-controller; modes `Off` (recommend only), `Initial`, `Recreate`, `Auto`/`InPlaceOrRecreate` (resize without restart where supported, K8s in-place Pod resize). Don't combine VPA and HPA on the same CPU/memory metric.
- **KEDA:** `ScaledObject` creates/drives an HPA from 60+ scalers (Kafka lag, SQS depth, Prometheus, cron) and can scale to **zero**.
- **Cluster Autoscaler:** adds nodes for unschedulable Pods via node groups (ASGs); **Karpenter:** provisions right-sized instances directly via EC2 Fleet using `NodePool` + `EC2NodeClass`, with consolidation and spot support.
- Autoscaling layers: *KEDA/HPA (pods) → Karpenter (nodes)*; PDBs and `do-not-disrupt` annotations constrain consolidation.

## Files
`hpa.yaml`, `vpa.yaml`, `keda-sqs-scaledobject.yaml`, `keda-kafka-scaledobject.yaml`, `karpenter-nodepool.yaml`, `load_test.sh`

## CLI cheat-sheet
```bash
kubectl autoscale deploy web --cpu-percent=60 --min=3 --max=30
kubectl get hpa -w ; kubectl describe hpa web
kubectl get vpa web-vpa -o jsonpath='{.status.recommendation.containerRecommendations}'
kubectl get scaledobject,hpa -A
kubectl get nodepool,nodeclaim,ec2nodeclass
kubectl logs -n karpenter deploy/karpenter | grep -E 'launched|disrupting'
```

## Real-world production use cases
1. **Flash sales** — HPA with fast scale-up (100% per 15 s) and slow scale-down (5 min window).
2. **Queue workers** — KEDA scales consumers by SQS `ApproximateNumberOfMessages` and to zero overnight.
3. **FinOps** — Karpenter consolidation + spot cuts compute spend 30-60%.

## Security & performance trade-offs
- HPA lag (metrics scrape ~15-30 s + pod startup) means pre-scaling for known spikes (cron triggers).
- Scale-to-zero adds cold-start latency.
- Karpenter consolidation causes Pod churn; protect with PDBs and `karpenter.sh/do-not-disrupt`.
- Missing resource `requests` breaks percentage-based HPA.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| HPA `<unknown>/60%` | metrics-server missing/unhealthy or no CPU requests |
| Flapping replicas | widen `stabilizationWindowSeconds`, tune thresholds |
| Pods Pending, no new node | NodePool limits/requirements too tight, IAM/subnet tags, instance quota |
| KEDA not scaling | check `kubectl describe scaledobject`, trigger auth, IRSA permissions |
