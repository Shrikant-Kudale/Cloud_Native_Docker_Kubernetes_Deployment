# Day 19 — Kubernetes Security: RBAC, ServiceAccounts, NetworkPolicies & PSS

**Date:** 2026-02-19

## Objective
Apply least privilege to humans and workloads, enforce zero-trust networking and baseline Pod hardening.

## Architecture deep-dive
- **RBAC:** `Role`/`ClusterRole` (verbs on resources) + `RoleBinding`/`ClusterRoleBinding` (to users, groups, ServiceAccounts). Additive only — no deny rules. Avoid wildcards and `cluster-admin`; beware escalation verbs (`bind`, `escalate`, `impersonate`, `create pods/exec`, `get secrets`).
- **ServiceAccounts:** one per workload; `automountServiceAccountToken: false` unless needed; use **projected, audience-bound, short-lived tokens** (`serviceAccountToken` volume) instead of legacy long-lived Secrets. Cloud IAM via IRSA/Workload Identity.
- **NetworkPolicy:** namespace-scoped L3/L4 allow-lists enforced by the CNI (Calico, Cilium). Pods are open until selected by a policy; start with **default-deny ingress+egress**, then allow DNS and explicit flows.
- **Pod Security Standards:** `privileged` / `baseline` / `restricted`, enforced by the built-in Pod Security Admission via namespace labels (`enforce`, `audit`, `warn`).
- Defence in depth: admission policies (Kyverno / ValidatingAdmissionPolicy), audit logging, image signing (Day 7).

## Files
`rbac.yaml`, `serviceaccount-projected-token.yaml`, `networkpolicies.yaml`, `pod-security-namespace.yaml`, `restricted-pod.yaml`, `rbac_audit.sh`

## CLI cheat-sheet
```bash
kubectl auth can-i list secrets -n prod --as=system:serviceaccount:prod:orders
kubectl auth can-i --list --as=jane@example.com -n prod
kubectl get rolebindings,clusterrolebindings -A -o wide | grep -i cluster-admin
kubectl label ns prod pod-security.kubernetes.io/enforce=restricted
kubectl apply --dry-run=server -f pod.yaml           # PSA warnings
kubectl exec netshoot -- curl -m3 http://db.prod:5432   # verify policy blocks
```

## Real-world production use cases
1. **Multi-tenant clusters** — per-team namespaces with RBAC + quotas + default-deny.
2. **PCI segmentation** — only the payments namespace may reach the card-vault egress CIDR.
3. **Break-glass access** — time-boxed ClusterRoleBinding with audit alerts.

## Security & performance trade-offs
- Default-deny egress breaks DNS, metrics scraping, webhooks and the API server access unless explicitly allowed.
- NetworkPolicy has no L7 or FQDN rules (use Cilium/Istio for those).
- `restricted` PSS requires `runAsNonRoot`, `seccompProfile: RuntimeDefault`, dropped capabilities — legacy images may need rework.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `forbidden: User ... cannot list resource` | `kubectl auth can-i`, check binding subject/namespace |
| Pod rejected: `violates PodSecurity "restricted"` | add securityContext fields per message |
| App can't resolve DNS after default-deny | allow egress UDP/TCP 53 to kube-dns |
| Policy seems ignored | CNI doesn't enforce NetworkPolicy (e.g. plain flannel) |
