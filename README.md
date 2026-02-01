# Cloud-Native-Docker-Kubernetes-Deployment

A 28-day, production-oriented sprint (**February 1 – February 28, 2026**) that takes you from Linux container primitives to a multi-region, GitOps-delivered Kubernetes platform. Every day contains an architecture deep-dive, CLI cheat-sheets, real-world use cases, security/performance trade-offs, troubleshooting runbooks and ready-to-use code (Dockerfiles, Compose stacks, Kubernetes manifests, Helm/Kustomize, Terraform, GitHub Actions, shell and Python).

> The files were authored statically. Review and adapt registry names, account IDs, domains and CIDRs to your environment before applying anything to a real cluster or cloud account.

## Container-to-cluster progression map

```
Namespaces/cgroups ─► Dockerfile ─► Multi-stage ─► Networking ─► Storage ─► Compose ─► Hardening/Signing
        │
        ▼
 Control plane ─► Pods ─► Deployments ─► Services/DNS ─► Ingress/Gateway ─► Config/Secrets
        │
        ▼
 PV/StatefulSets ─► Jobs/DaemonSets ─► Resources/Probes/PDB ─► Scheduling ─► Autoscaling ─► RBAC/NetPol/PSS
        │
        ▼
 Helm ─► Kustomize ─► ArgoCD ─► Service Mesh ─► Observability
        │
        ▼
 EKS/GKE/AKS (Terraform) ─► Fargate/Cloud Run/ACA ─► CI/CD (GitHub Actions) ─► Capstone: e-commerce platform
```

## 28-day roadmap

- **Phase 1 — Containers (Docker)** — Day 01 to Day 07 (Feb 01 – Feb 07)
- **Phase 2 — Kubernetes Fundamentals** — Day 08 to Day 13 (Feb 08 – Feb 13)
- **Phase 3 — Stateful, Scheduling, Scaling & Security** — Day 14 to Day 19 (Feb 14 – Feb 19)
- **Phase 4 — Delivery, Mesh & Observability** — Day 20 to Day 24 (Feb 20 – Feb 24)
- **Phase 5 — Cloud Platforms, CI/CD & Capstone** — Day 25 to Day 28 (Feb 25 – Feb 28)

## Folder index

| Day | Date | Folder | Topic |
|---|---|---|---|
| 01 | 2026-02-01 | [`Day-01`](Day-01/) | Container Internals — Linux Namespaces, cgroups v2 & UnionFS |
| 02 | 2026-02-02 | [`Day-02`](Day-02/) | Writing Production Dockerfiles & Layer Caching Optimization |
| 03 | 2026-02-03 | [`Day-03`](Day-03/) | Multi-Stage Builds, Distroless & Scratch Minimal Images |
| 04 | 2026-02-04 | [`Day-04`](Day-04/) | Docker Networking — Bridge, Host, Overlay, Macvlan & DNS |
| 05 | 2026-02-05 | [`Day-05`](Day-05/) | Docker Storage — Volumes, Bind Mounts, tmpfs & Backup Drivers |
| 06 | 2026-02-06 | [`Day-06`](Day-06/) | Multi-Container Orchestration with Docker Compose |
| 07 | 2026-02-07 | [`Day-07`](Day-07/) | Container Security Hardening & Supply Chain Signing |
| 08 | 2026-02-08 | [`Day-08`](Day-08/) | Kubernetes Control Plane & Node Architecture Deep Dive |
| 09 | 2026-02-09 | [`Day-09`](Day-09/) | Core Workloads — Pods, Multi-Container Patterns & ReplicaSets |
| 10 | 2026-02-10 | [`Day-10`](Day-10/) | Deployments & Zero-Downtime Release Strategies |
| 11 | 2026-02-11 | [`Day-11`](Day-11/) | Kubernetes Services, CoreDNS & EndpointSlices |
| 12 | 2026-02-12 | [`Day-12`](Day-12/) | Ingress Controllers & Kubernetes Gateway API |
| 13 | 2026-02-13 | [`Day-13`](Day-13/) | Configuration & Secrets Management at Scale |
| 14 | 2026-02-14 | [`Day-14`](Day-14/) | Persistent Storage — PV, PVC, StorageClasses & StatefulSets |
| 15 | 2026-02-15 | [`Day-15`](Day-15/) | Jobs, CronJobs & DaemonSets for Cluster Operations |
| 16 | 2026-02-16 | [`Day-16`](Day-16/) | Resource Management, QoS Classes, Probes & PodDisruptionBudgets |
| 17 | 2026-02-17 | [`Day-17`](Day-17/) | Advanced Scheduling — Affinity, Taints, Tolerations & Topology Spread |
| 18 | 2026-02-18 | [`Day-18`](Day-18/) | Autoscaling — HPA, VPA, KEDA & Cluster Autoscaler / Karpenter |
| 19 | 2026-02-19 | [`Day-19`](Day-19/) | Kubernetes Security — RBAC, ServiceAccounts, NetworkPolicies & PSS |
| 20 | 2026-02-20 | [`Day-20`](Day-20/) | Packaging & Templating Applications with Helm |
| 21 | 2026-02-21 | [`Day-21`](Day-21/) | Declarative Multi-Environment Overlays with Kustomize |
| 22 | 2026-02-22 | [`Day-22`](Day-22/) | GitOps Continuous Delivery with ArgoCD |
| 23 | 2026-02-23 | [`Day-23`](Day-23/) | Service Mesh Architecture — Istio / Linkerd Traffic & mTLS |
| 24 | 2026-02-24 | [`Day-24`](Day-24/) | Cloud-Native Observability — Prometheus, Grafana, Loki & OpenTelemetry |
| 25 | 2026-02-25 | [`Day-25`](Day-25/) | Managed Cloud Kubernetes — AWS EKS, GKE & Azure AKS Blueprints |
| 26 | 2026-02-26 | [`Day-26`](Day-26/) | Serverless Containers — AWS ECS Fargate, Google Cloud Run & Azure Container Apps |
| 27 | 2026-02-27 | [`Day-27`](Day-27/) | End-to-End CI/CD Pipeline — GitHub Actions to Multi-Region Cloud |
| 28 | 2026-02-28 | [`Day-28`](Day-28/) | End-to-End Capstone — Production E-Commerce Microservices Platform |

## Repository layout

```
Cloud-Native-Docker-Kubernetes-Deployment/
├── README.md                    # this file
├── repo_metadata.json           # repo metadata + day → date → files manifest
├── backdate_commit_pipeline.py  # interactive, stdlib-only commit generator
├── .gitignore
└── Day-01 … Day-28/
    ├── README.md                # deep-dive, cheat-sheet, use cases, trade-offs, runbook
    ├── metadata.json            # day, ISO date, topic, 12 commit messages
    └── …                        # Dockerfiles, YAML, Helm, Terraform, scripts, sample services
```

## Prerequisites (for when you apply the labs)

Docker 26+ with BuildKit/buildx, kubectl 1.30+, kind or minikube, Helm 3.14+, Kustomize 5+, Terraform 1.7+, cloud CLIs (aws, gcloud, az), Trivy, Syft, Cosign, istioctl and the ArgoCD CLI as needed per day.

## Using the commit pipeline

```bash
unzip Cloud-Native-Docker-Kubernetes-Deployment.zip && cd Cloud-Native-Docker-Kubernetes-Deployment
python backdate_commit_pipeline.py        # asks for min/max commits per day
git remote add origin <your-repo-url>
git push -u origin main
```

Set `git config user.name` / `user.email` first (the script will ask if they are missing). Use the email associated with your GitHub account so commits are attributed to it.

## Suggested study flow

1. Read the day's `README.md` (≈15 min).
2. Skim the manifests/code and run them in a disposable lab (kind/minikube or a sandbox cloud account).
3. Answer the troubleshooting table by deliberately breaking something.
4. Commit your own notes alongside the day's folder.
