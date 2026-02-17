# Day 17 — Advanced Scheduling: Affinity, Taints, Tolerations & Topology Spread

**Date:** 2026-02-17

## Objective
Control where Pods land: pin to node pools, co-locate or separate workloads, isolate GPU/spot capacity and spread replicas across zones.

## Architecture deep-dive
- **Scheduler cycle:** queue → *Filter* (feasibility: resources, taints, affinity, volumes) → *Score* (spreading, image locality, affinity weights) → *Bind*.
- **nodeSelector:** simple label equality. **Node affinity:** `requiredDuringSchedulingIgnoredDuringExecution` (hard) / `preferred...` (soft, weighted) with operators `In, NotIn, Exists, Gt, Lt`.
- **Pod affinity / anti-affinity:** co-locate (cache next to app) or separate (replicas on different nodes) using a `topologyKey` (`kubernetes.io/hostname`, `topology.kubernetes.io/zone`).
- **Taints & tolerations:** nodes *repel* Pods unless tolerated. Effects: `NoSchedule`, `PreferNoSchedule`, `NoExecute`. Pair taints with node affinity — a toleration only *allows*, it doesn't *attract*.
- **topologySpreadConstraints:** `maxSkew`, `topologyKey`, `whenUnsatisfiable` (`DoNotSchedule`/`ScheduleAnyway`), `minDomains`, `nodeAffinityPolicy`. Preferred over anti-affinity for even multi-AZ spread.
- **Priority & preemption:** `PriorityClass` lets critical Pods evict lower-priority ones.

## Files
`node-labels-taints.sh`, `affinity-deployment.yaml`, `gpu-spot-tolerations.yaml`, `topology-spread.yaml`, `priorityclass.yaml`

## CLI cheat-sheet
```bash
kubectl label node ip-10-0-1-5 workload=general
kubectl taint node gpu-1 nvidia.com/gpu=present:NoSchedule
kubectl taint node gpu-1 nvidia.com/gpu-               # remove
kubectl get nodes -L topology.kubernetes.io/zone,node.kubernetes.io/instance-type
kubectl get pods -o wide -l app=web --sort-by=.spec.nodeName
kubectl describe pod <pending> | sed -n '/Events/,$p'
```

## Real-world production use cases
1. **ML inference** on GPU nodes only; general Pods never land there (taint) and inference Pods always do (affinity).
2. **Spot savings** — stateless workers tolerate `spot` taint; databases stay on on-demand.
3. **HA** — 6 replicas spread across 3 AZs with maxSkew 1 survive a zone outage.

## Security & performance trade-offs
- Hard anti-affinity on hostname limits replicas to node count and breaks scale-out when nodes are scarce — use soft rules or spread constraints.
- Inter-pod affinity is expensive for the scheduler in clusters >5k Pods.
- Dedicated node pools improve isolation (multi-tenancy) but reduce bin-packing efficiency.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `0/6 nodes available: 3 node(s) had untolerated taint` | add toleration or schedule elsewhere |
| `didn't match pod anti-affinity rules` | relax to preferred or add nodes |
| Skewed zone distribution after scale-down | use Descheduler or `matchLabelKeys: [pod-template-hash]` |
| Pods evicted from tainted node | `NoExecute` taint without toleration; set `tolerationSeconds` |
