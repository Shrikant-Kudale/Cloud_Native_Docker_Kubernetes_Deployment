# Day 20 — Packaging & Templating Applications with Helm

**Date:** 2026-02-20

## Objective
Package a web application as a reusable Helm chart with helpers, conditional resources, hooks, tests and per-environment values.

## Architecture deep-dive
- **Chart anatomy:** `Chart.yaml` (metadata, dependencies), `values.yaml` (defaults, documented API), `templates/` (Go templates + Sprig), `_helpers.tpl` (named templates), `NOTES.txt` (post-install message), `charts/` (subcharts), `templates/tests/` (`helm test`).
- **Release lifecycle:** `helm install/upgrade` renders templates → applies → stores release state as a Secret (`sh.helm.release.v1.*`) enabling `helm rollback`.
- **Values precedence:** chart `values.yaml` < `-f file` (left → right) < `--set`. Layer `values.yaml` + `values-<env>.yaml`.
- **Hooks:** `helm.sh/hook: pre-install,pre-upgrade` Jobs for DB migrations; `hook-delete-policy` cleans up.
- **Checksum annotations** (`checksum/config`) force rolling restarts when ConfigMaps change.
- **Conditionals:** `{{- if .Values.ingress.enabled }}`, `{{- with }}`, `{{- range }}`, `required`, `fail`, `toYaml | nindent`.
- Supply chain: package (`helm package`), sign (`--sign`/cosign), push to OCI registry (`helm push`).

## Files
`webapp-chart/` — `Chart.yaml`, `values.yaml`, `values-dev.yaml`, `values-staging.yaml`, `values-prod.yaml`, `templates/{_helpers.tpl, deployment.yaml, service.yaml, ingress.yaml, hpa.yaml, pdb.yaml, serviceaccount.yaml, configmap.yaml, NOTES.txt, hooks/migrate-job.yaml, tests/test-connection.yaml}`, `.helmignore`

## CLI cheat-sheet
```bash
helm lint webapp-chart -f webapp-chart/values-prod.yaml
helm template shop webapp-chart -f webapp-chart/values-dev.yaml | kubeconform -strict -
helm upgrade --install shop webapp-chart -n shop --create-namespace -f webapp-chart/values-prod.yaml --atomic --timeout 5m
helm diff upgrade shop webapp-chart -f webapp-chart/values-prod.yaml   # plugin: helm-diff
helm history shop -n shop ; helm rollback shop 2 -n shop
helm test shop -n shop
helm package webapp-chart && helm push webapp-1.0.0.tgz oci://ghcr.io/acme/charts
```

## Real-world production use cases
1. **Internal platform chart** — a standard "web service" chart adopted by 50 teams, versioned via OCI.
2. **Environment promotion** — same chart version, different values files, promoted through ArgoCD.
3. **Third-party installs** — ingress-nginx, cert-manager, kube-prometheus-stack.

## Security & performance trade-offs
- Templating logic makes charts hard to review; keep values-driven and lint in CI.
- `--atomic` rolls back failed upgrades automatically but can hide root cause; always capture events.
- Helm stores values in release Secrets — never put raw secrets in values; use ESO/Sealed Secrets.
- Large charts hit the 1 MiB Secret limit for release history.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `YAML parse error` | `helm template --debug`, check `nindent` levels |
| `another operation (install/upgrade) is in progress` | `helm rollback` or delete pending release Secret |
| Hook Job re-runs unexpectedly | set `helm.sh/hook-delete-policy: before-hook-creation` |
| Changes to ConfigMap don't restart Pods | add `checksum/config` annotation |
