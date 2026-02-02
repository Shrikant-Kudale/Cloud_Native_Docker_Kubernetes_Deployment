# Day 02 — Production Dockerfiles & Layer-Cache Optimization

**Date:** 2026-02-02

## Objective
Build a fast, reproducible, non-root FastAPI image using BuildKit cache mounts, correct instruction ordering and a `HEALTHCHECK`.

## Architecture deep-dive
- **Layer cache rule:** a layer is reused only if its instruction *and all parent layers* are unchanged. Order instructions from least- to most-frequently-changing: base image → OS packages → dependency manifests → install → source code.
- **BuildKit cache mounts** (`RUN --mount=type=cache,target=/root/.cache/pip`) persist package-manager caches *between builds* without baking them into a layer.
- **`.dockerignore`** shrinks the build context (faster uploads) and prevents secrets (`.env`, `.git`) leaking into `COPY . .`.
- **Non-root `USER`** with a fixed numeric UID is required by Kubernetes `runAsNonRoot` admission checks.
- **`HEALTHCHECK`** gives Docker/Compose a liveness signal; in Kubernetes use probes instead (the directive is ignored).
- **PID 1 / signals:** use exec-form `CMD ["uvicorn", ...]` so SIGTERM reaches the process; add `--init` or `tini` when the app spawns children.

## Files
`Dockerfile`, `.dockerignore`, `requirements.txt`, `app/main.py`, `docker-compose.yml`

## CLI cheat-sheet
```bash
export DOCKER_BUILDKIT=1
docker build -t fastapi-prod:dev .
docker build --progress=plain --no-cache -t fastapi-prod:nocache .
docker history fastapi-prod:dev
docker run --rm -p 8000:8000 --init fastapi-prod:dev
docker inspect --format '{{json .State.Health}}' <ctr>
docker buildx build --cache-to type=local,dest=.cache --cache-from type=local,src=.cache .
```

## Real-world production use cases
1. **CI build time** — GitHub Actions with `cache-from/cache-to type=gha` cut 6-minute builds to ~40 s.
2. **Monorepos** — per-service `.dockerignore` stops one service's change from invalidating every image.
3. **Compliance** — fixed UID + read-only rootfs satisfies PCI/SOC2 container baselines.

## Security & performance trade-offs
- Pin base images by digest for reproducibility, but automate updates (Renovate/Dependabot) or you freeze CVEs.
- `--mount=type=cache` speeds builds but can mask missing dependency pins; run a clean `--no-cache` build weekly.
- `python:3.12-slim` is ~50 MB vs `alpine` ~15 MB but avoids musl wheel incompatibilities.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Cache busts on every build | `COPY requirements.txt` *before* `COPY . .`; check `.dockerignore` excludes volatile files |
| `Permission denied` writing logs | chown paths in build, or write to `/tmp` / volume |
| Container "unhealthy" | `docker inspect` health log; ensure `curl`/python probe exists in image |
| SIGTERM ignored, 10 s stop delay | use exec-form CMD, `--init` |
