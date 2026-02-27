# Day 27 — End-to-End CI/CD: GitHub Actions to Multi-Region Cloud

**Date:** 2026-02-27

## Objective
Ship a container from commit to production in two regions with quality gates: lint → build (multi-arch) → scan → push → sign → GitOps manifest promotion.

## Architecture deep-dive
```
PR ──► lint (Hadolint, kubeconform, ruff, tests)
main ─► buildx multi-arch (amd64+arm64, GHA cache) ─► Trivy scan (fail HIGH/CRITICAL) ─► push GHCR + ECR (OIDC, no static keys)
      ─► Cosign keyless sign + SBOM attest ─► bump image digest in config repo/overlay ─► ArgoCD syncs us-east-1 + eu-west-1
```
- **OIDC federation:** GitHub issues a short-lived JWT; AWS `aws-actions/configure-aws-credentials` assumes a role whose trust policy restricts `repo:org/repo:ref:refs/heads/main`. No long-lived secrets.
- **Quality gates:** Hadolint (Dockerfile), kubeconform (K8s schema), Trivy (CVE/secret/misconfig), unit tests, SBOM.
- **Immutable artifacts:** deploy by **digest**, tag with git SHA + semver.
- **Promotion:** CI commits the new digest to the staging overlay; production via PR/approval (GitHub Environment protection rules).
- **Multi-region:** one image replicated by ECR replication; ArgoCD ApplicationSet targets each region's cluster.
- **Supply chain:** `permissions:` least-privilege per job, pinned action SHAs, `concurrency` cancels superseded runs.

## Files
`.github/workflows/deploy.yml` (copy to repo root `.github/workflows/` to activate), `.hadolint.yaml`, `app/` (service + tests + Dockerfile), `deploy/` (Kustomize base + prod overlay), `scripts/promote_image.sh`, `scripts/ecr_replication.tf`, `aws_oidc_role.tf`

## CLI cheat-sheet
```bash
hadolint --config .hadolint.yaml app/Dockerfile
kustomize build deploy/overlays/prod | kubeconform -strict -summary -
docker buildx create --use --name multi && docker buildx build --platform linux/amd64,linux/arm64 -t ghcr.io/acme/api:test --push app
trivy image --severity HIGH,CRITICAL --exit-code 1 ghcr.io/acme/api:test
cosign verify ghcr.io/acme/api@sha256:... --certificate-identity-regexp 'https://github.com/acme/.*' --certificate-oidc-issuer https://token.actions.githubusercontent.com
gh run watch ; gh workflow run deploy.yml -f environment=staging
```

## Real-world production use cases
1. **Regulated release flow** — every artifact has SBOM, signature and provenance; auditors trace commit → digest → cluster.
2. **Trunk-based development** — merge to main deploys to staging in <10 min.
3. **Global availability** — same digest in two regions; rollback = revert the promotion commit.

## Security & performance trade-offs
- Multi-arch builds under QEMU are slow; use native arm64 runners or cross-compilation.
- Scanning fails builds on newly-disclosed CVEs; use `ignore-unfixed` and scheduled rescans instead of blocking unrelated PRs.
- Self-hosted runners speed builds but need hardening/ephemeral isolation.
- `pull_request_target` + checkout of PR code is dangerous; avoid.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | trust policy `sub`/`aud` mismatch; workflow needs `id-token: write` |
| Cache never hits | use `cache-from: type=gha` with stable `scope`; same Dockerfile instruction order |
| Trivy DB rate-limit | cache DB or mirror to GHCR (`TRIVY_DB_REPOSITORY`) |
| Promotion push rejected | branch protection; use a GitHub App token or PR-based promotion |
