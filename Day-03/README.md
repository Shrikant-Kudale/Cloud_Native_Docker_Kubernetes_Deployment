# Day 03 — Multi-Stage Builds, Distroless & Scratch Images

**Date:** 2026-02-03

## Objective
Shrink a 900 MB+ build-tool image into a <25 MB runtime image, compare base-image families and gate builds with Trivy.

## Architecture deep-dive
- **Multi-stage build:** compile in a fat `builder` stage (compilers, headers, package caches), then `COPY --from=builder` only the artifact into a minimal final stage. Build tooling never ships.
- **`scratch`:** empty image. Works for static Go/Rust binaries (`CGO_ENABLED=0`). You must copy CA certificates, `/etc/passwd` (for a non-root user) and timezone data yourself.
- **Distroless (`gcr.io/distroless/*`):** no shell, no package manager, only runtime + CA certs + tzdata. Variants: `static`, `base`, `cc`, `python3`, `java`, `nodejs`. `:nonroot` tag runs as UID 65532.
- **Alpine vs Debian slim:** Alpine (musl, ~5 MB) is tiny but can break glibc-only wheels and has DNS/perf quirks; Debian slim (glibc, ~30 MB+) has broad compatibility and a faster patch cadence for CVEs.
- **Debuggability:** use `kubectl debug -it --image=busybox --target=app` (ephemeral containers) or `:debug` distroless tags instead of shipping a shell.

| Image | Approx. size |
|---|---|
| `golang:1.23` as runtime (`Dockerfile.fat`) | ~850 MB |
| `debian:bookworm-slim` + binary | ~75 MB |
| `distroless/static:nonroot` + binary | ~8 MB |
| `scratch` + binary | ~6 MB |

## Files
`main.go`, `go.mod`, `Dockerfile` (scratch), `Dockerfile.distroless-python`, `app.py`, `Dockerfile.fat`, `trivy.yaml`, `compare_sizes.sh`

## CLI cheat-sheet
```bash
docker build -f Dockerfile.fat -t hello:fat .
docker build -t hello:scratch .
docker images | grep hello
trivy image --config trivy.yaml hello:scratch
trivy fs --scanners vuln,secret,misconfig .
dive hello:fat                       # layer-by-layer explorer
docker buildx build --target builder -t hello:builder .   # debug a stage
```

## Real-world production use cases
1. **Fintech APIs** shipped as `distroless/static` pass auditors' "no shell in prod" control.
2. **Edge/IoT** — 6 MB images pull in seconds on constrained links.
3. **Faster autoscale** — smaller images reduce node image-pull latency during scale-out.

## Security & performance trade-offs
- Smaller attack surface and fewer CVEs, but harder interactive debugging.
- `scratch` has no CA bundle — HTTPS calls fail unless you copy `/etc/ssl/certs/ca-certificates.crt`.
- Static linking removes glibc patch dependency but you must rebuild for every Go stdlib CVE.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `exec format error` | build with `--platform` matching node arch (`GOARCH`) |
| `x509: certificate signed by unknown authority` | copy CA certs into scratch |
| `exec: "sh": not found` | distroless has no shell; use exec-form CMD / ephemeral debug container |
| Trivy fails CI on unfixed CVEs | use `ignore-unfixed: true` and `.trivyignore` with expiry comments |
