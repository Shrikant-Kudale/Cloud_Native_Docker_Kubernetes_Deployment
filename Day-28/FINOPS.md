# FinOps Cost-Optimization Guide — E-Commerce Platform

## 1. Know where money goes
| Cost driver | Typical share | Lever |
|---|---|---|
| Compute (nodes) | 50–65% | right-sizing, spot, Karpenter consolidation, ARM (Graviton) |
| Data transfer (inter-AZ, NAT, egress) | 10–20% | topology-aware routing, VPC endpoints, CDN |
| Storage (EBS, snapshots, logs) | 10–15% | gp3 sizing, lifecycle policies, log retention |
| Managed services (LB, RDS, observability) | 10–20% | consolidate LBs, tune retention, sampling |

Tag everything (`team`, `service`, `env`, `cost-center`) and use OpenCost/Kubecost for per-namespace and per-service showback.

## 2. Right-size workloads
1. Run VPA in `Off` mode for 2 weeks; compare `recommendation.target` with requests.
2. Set requests ≈ p90 usage, memory limit = request, avoid CPU limits on latency-critical services.
3. Target 60–70% average node utilisation; below 40% means over-provisioning.
4. Remove idle namespaces and dev stacks overnight (scale to zero with KEDA cron or `kube-downscaler`).

## 3. Buy compute smartly
- **Baseline:** Compute Savings Plans / committed use for the steady floor (typically 40–60% of peak).
- **Burst:** Spot for `gateway`/`notifications` replicas (tolerate interruptions; PDB + topology spread).
- **Never spot:** PostgreSQL, Redis with persistence.
- **ARM:** multi-arch images (Day 27) allow Graviton nodes for ~20% better price/performance.

## 4. Reduce network spend
- `trafficDistribution: PreferClose` to keep service traffic in-AZ.
- Gateway endpoints for S3/DynamoDB; interface endpoints for ECR/CloudWatch to cut NAT processing.
- CDN for static assets; compress responses; keep inter-region chatter minimal.

## 5. Control storage & observability costs
- Delete unattached PVs/snapshots weekly; use `Retain` only for databases.
- Metrics: drop high-cardinality labels, 15 d local retention + object storage downsampling.
- Logs: sample debug logs, 7 d hot / 30 d cold; traces: tail-sample 10% + errors.

## 6. Guardrails
- ResourceQuota + LimitRange per namespace; budget alerts at 50/80/100%.
- Karpenter NodePool `limits` cap runaway scaling.
- CI check: fail PRs that add requests >2x the previous value without justification.

## 7. Example monthly model (illustrative, us-east-1, on-demand list prices)
| Item | Qty | Unit | Monthly |
|---|---|---|---|
| m6i.large nodes (baseline, 1-yr savings plan ~-35%) | 6 | ~$70 | ~$273 |
| Spot nodes (avg -65%) | 6 | ~$30 | ~$180 |
| EBS gp3 (110 GiB) + snapshots | 1 | — | ~$15 |
| NAT gateways (3) + data | 3 | ~$33 + data | ~$130 |
| ALB | 1 | ~$25 | ~$25 |
| **Total (rough)** | | | **≈ $620** |

Replace figures with your region's current pricing and measured usage; treat this as a structure for tracking, not a quote.

## 8. KPIs
Cost per 1,000 orders · cost per request · cluster utilisation · % spot · idle spend · savings plan coverage/utilisation.
