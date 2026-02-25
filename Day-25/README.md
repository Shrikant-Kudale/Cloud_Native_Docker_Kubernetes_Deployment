# Day 25 — Managed Cloud Kubernetes: AWS EKS, GKE & Azure AKS Blueprints

**Date:** 2026-02-25

## Objective
Provision production-grade managed clusters with Terraform: multi-AZ VPC, EKS with managed node groups, OIDC provider and IRSA roles; plus equivalent GKE and AKS blueprints.

## Architecture deep-dive
- **EKS:** AWS-managed control plane (multi-AZ), data plane via managed node groups, Karpenter, or Fargate. Add-ons: VPC CNI, CoreDNS, kube-proxy, EBS CSI, Pod Identity agent.
- **VPC design:** 3 AZs; private subnets for nodes (egress via NAT), public subnets for load balancers; subnet tags `kubernetes.io/role/elb` / `internal-elb` and `karpenter.sh/discovery`. VPC CNI assigns VPC IPs to Pods — plan CIDR size (prefix delegation).
- **IRSA:** cluster OIDC provider + IAM role whose trust policy matches `system:serviceaccount:<ns>:<sa>` → pods get short-lived AWS creds without node-wide permissions. (EKS Pod Identity is the newer alternative.)
- **GKE:** regional cluster, VPC-native (alias IPs), Workload Identity, release channels, Autopilot or Standard node pools.
- **AKS:** system + user node pools, Azure CNI Overlay, Entra ID (AAD) integration, Workload Identity (OIDC issuer).
- **Security baseline:** private endpoint or restricted public CIDRs, secrets encryption with KMS, control-plane logging, IMDSv2 hop limit 1, node IAM least privilege.
- **State:** remote Terraform state (S3 + DynamoDB lock / GCS / Azure Storage).

## Files
`versions.tf`, `variables.tf`, `main.tf`, `outputs.tf`, `terraform.tfvars.example`, `modules/vpc/*`, `modules/eks/*`, `irsa.tf`, `gke/main.tf`, `aks/main.tf`

## CLI cheat-sheet
```bash
terraform init && terraform fmt -recursive && terraform validate
terraform plan -out=tfplan && terraform apply tfplan
aws eks update-kubeconfig --name prod-cluster --region us-east-1
gcloud container clusters get-credentials prod-gke --region us-central1
az aks get-credentials -g prod-rg -n prod-aks
kubectl get nodes -L topology.kubernetes.io/zone,eks.amazonaws.com/nodegroup
aws iam get-role --role-name prod-cluster-s3-reader-irsa
```

## Real-world production use cases
1. **Landing zone** — standardised cluster module consumed by every product team.
2. **Least-privilege workloads** — S3/DynamoDB/SQS access via IRSA per service account.
3. **Multi-cloud DR** — same app on EKS and GKE behind global DNS failover.

## Security & performance trade-offs
- Public API endpoint is convenient; restrict `public_access_cidrs` or go private + bastion/VPN.
- NAT gateways per AZ cost ~$33/month each + data; share one for dev, three for prod.
- Managed node groups simplify upgrades; Karpenter yields better bin-packing and spot support.
- Upgrade control plane first, then nodes; add-ons last; one minor version at a time.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `You must be logged in to the server` | `aws eks update-kubeconfig`, check aws-auth/access entries |
| Nodes don't join | subnets/route to NAT, node role policies, security groups |
| `AccessDenied` from pod | SA annotation role ARN, trust policy `sub`, token audience `sts.amazonaws.com` |
| Pod IP exhaustion | enable prefix delegation or secondary CIDR |
