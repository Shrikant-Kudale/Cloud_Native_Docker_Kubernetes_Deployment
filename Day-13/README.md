# Day 13 — Configuration & Secrets Management at Scale

**Date:** 2026-02-13

## Objective
Decouple config from images, protect secrets in Git (Sealed Secrets) and sync from external stores (External Secrets Operator → AWS Secrets Manager / HashiCorp Vault).

## Architecture deep-dive
- **ConfigMap:** non-sensitive key/values; consume as env vars, files (volume), or CLI args. Volume-mounted ConfigMaps update eventually (~1 min); env vars do not update without restart. **Immutable** ConfigMaps/Secrets (`immutable: true`) reduce kube-apiserver watch load and prevent accidental edits — roll by name suffix/hash.
- **Secret:** base64 ≠ encryption. Enable **etcd encryption at rest (KMS)**, restrict RBAC `get/list secrets`, prefer volume mounts over env vars (env leaks into `ps`, crash dumps).
- **Sealed Secrets:** `kubeseal` encrypts with the controller's public key → safe to commit; only the in-cluster controller can decrypt (cluster- or namespace-scoped).
- **External Secrets Operator (ESO):** `SecretStore`/`ClusterSecretStore` (provider auth) + `ExternalSecret` (what to fetch, refresh interval) → creates native Secrets. Auth with IRSA / Workload Identity / Vault Kubernetes auth — no static creds.
- **Rotation:** short `refreshInterval`, app reloads via Reloader/stakater annotation or file watch.

## Files
`configmap.yaml`, `secret-and-deployment.yaml`, `sealedsecret-example.yaml`, `seal_secret.sh`, `external-secrets-aws.yaml`, `external-secrets-vault.yaml`

## CLI cheat-sheet
```bash
kubectl create configmap app-config --from-file=config.yaml --dry-run=client -o yaml
kubectl get secret db-creds -o jsonpath='{.data.password}' | base64 -d
kubectl create secret generic db-creds --from-literal=password=... --dry-run=client -o yaml | kubeseal --format yaml
kubectl get externalsecret,secretstore -A
kubectl annotate externalsecret db-creds force-sync=$(date +%s) --overwrite
helm install external-secrets external-secrets/external-secrets -n external-secrets --create-namespace
```

## Real-world production use cases
1. **GitOps** — SealedSecrets/ExternalSecrets are safe to store in the ArgoCD repo.
2. **Compliance** — central rotation in AWS Secrets Manager (90-day RDS password rotation) flows into pods automatically.
3. **Multi-cluster** — one Vault, many clusters, each with its own Kubernetes auth role.

## Security & performance trade-offs
- Sealed Secrets private key loss = unrecoverable secrets; back it up (`kubectl get secret -n kube-system -l sealedsecrets.bitnami.com/sealed-secrets-key`).
- ESO polls providers: high-frequency refresh across many secrets can hit API rate limits/cost.
- Secrets mounted as files are visible to anyone who can `exec` into the Pod.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `CreateContainerConfigError` | referenced Secret/ConfigMap key missing |
| ExternalSecret `SecretSyncedError` | check IAM/Vault policy, store auth, `kubectl describe externalsecret` |
| SealedSecret unseal fails | wrong namespace/name scope or controller key rotated; reseal |
| Pod not picking new config | env var source → restart; use Reloader annotation |
