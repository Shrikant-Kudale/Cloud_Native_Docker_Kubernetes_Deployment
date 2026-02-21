# Day 21 — Declarative Multi-Environment Overlays with Kustomize

**Date:** 2026-02-21

## Objective
Maintain one base and three environment overlays (`dev`, `staging`, `prod`) without templating, using patches, generators and image transformers.

## Architecture deep-dive
- **Base + overlays:** `base/` contains environment-agnostic manifests; each overlay references `../../base` and applies transformations. Built into `kubectl` (`kubectl apply -k`).
- **Transformers:** `namePrefix/nameSuffix`, `namespace`, `commonLabels/labels`, `commonAnnotations`, `images` (retag/rename without editing YAML), `replicas`.
- **Patches:** *strategic merge* (`patches` with a partial manifest — lists merge by key) and *JSON 6902* (`op: add/replace/remove` with a path — precise edits).
- **Generators:** `configMapGenerator` / `secretGenerator` append a content hash to the name so changes trigger rollouts and references are rewritten automatically.
- **Components** (`kind: Component`) package reusable opt-in features (e.g. monitoring sidecar).
- **Helm vs Kustomize:** Kustomize = patching real YAML (transparent diffs); Helm = parameterised templates + lifecycle. They combine (`helmCharts:` inflator, ArgoCD supports both).

## Files
`base/{kustomization,deployment,service,hpa}.yaml`, `overlays/{dev,staging,prod}/kustomization.yaml` plus patch files, `build_all.sh`

## CLI cheat-sheet
```bash
kubectl kustomize overlays/prod | less
kubectl apply -k overlays/staging
kubectl diff -k overlays/prod
kustomize build overlays/dev | kubeconform -strict -summary -
kustomize edit set image ghcr.io/acme/shop=ghcr.io/acme/shop:1.4.3   # in an overlay dir (CI promotion)
```

## Real-world production use cases
1. **GitOps promotion** — CI bumps `images[].newTag` in the staging overlay; a PR promotes to prod.
2. **Per-environment resources** — dev runs 1 replica without HPA; prod runs 6 with PDB and topology spread.
3. **Third-party patching** — overlay upstream manifests without forking.

## Security & performance trade-offs
- Overlays can silently drift from base semantics — always `kubectl diff -k` in CI.
- `secretGenerator` from literals commits secrets; use files from ESO/SealedSecrets instead.
- JSON patches are brittle to list-index changes; prefer strategic merge for lists with keys.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `no matches for Id ...; failed to find unique target for patch` | patch `target` name/kind/group must match after prefix rules |
| Old ConfigMap name referenced | reference by base name; Kustomize rewrites the hashed name |
| Image not changed | `images[].name` must match the *original* image name in base |
| `security; file is not in or below` | enable `--load-restrictor LoadRestrictionsNone` or restructure paths |
