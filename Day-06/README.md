# Day 06 — Multi-Container Orchestration with Docker Compose

**Date:** 2026-02-06

## Objective
Compose a full-stack system: FastAPI backend, React/Nginx frontend, PostgreSQL, Redis and a Celery worker, with health-gated startup, one-shot migration (init) container, profiles and file-based secrets.

## Architecture deep-dive
```
 browser ──► frontend (Nginx, static React) ──/api──► backend (FastAPI)
                                                       │   │
                                         Postgres ◄────┘   └──► Redis (broker + cache)
                                                                   ▲
                                              worker (Celery) ─────┘──► Postgres
              migrate (one-shot init container) ──► Postgres
```
- **`depends_on` with conditions:** `service_healthy` (wait for healthcheck) and `service_completed_successfully` (init/migration containers). Plain `depends_on` only orders start, not readiness.
- **Profiles:** `--profile tools` / `--profile monitoring` enable optional services (pgadmin, flower) without editing the file.
- **Secrets:** file-backed secrets mount at `/run/secrets/<name>` (tmpfs); apps read `*_FILE` env conventions.
- **Env layering:** `.env` (interpolation) < `environment:` < CLI `-e`. Override files: `docker-compose.override.yml` for dev, `-f docker-compose.prod.yml` for prod.
- **Resource limits:** `deploy.resources.limits` is honoured by `docker compose` v2.

## Files
`docker-compose.yml`, `.env.example`, `backend/` (Dockerfile, FastAPI app, Celery tasks, migration script), `frontend/` (Vite React app, Nginx config, Dockerfile), `secrets/`

## CLI cheat-sheet
```bash
cp .env.example .env
docker compose up -d --build
docker compose ps --format 'table {{.Name}}\t{{.Status}}'
docker compose --profile tools up -d pgadmin
docker compose logs -f worker backend
docker compose exec backend python -c "import app.tasks as t; print(t.add.delay(2,3).get(timeout=5))"
docker compose down -v          # also drops volumes
docker compose config           # render the final merged file
```

## Real-world production use cases
1. **Staging environments** that mirror prod topology on a single VM.
2. **Developer onboarding** — `docker compose up` replaces a 20-step wiki.
3. **Integration tests in CI** — spin up dependencies, run tests, tear down.

## Security & performance trade-offs
- Compose is single-host: no self-healing across nodes. Use it for dev/CI/small deployments; Kubernetes beyond that.
- Don't commit real secrets; `secrets/*.txt` here are dev samples.
- `restart: unless-stopped` + healthchecks gives crash recovery but not rolling updates.
- Redis without auth is only acceptable on an internal network (as configured here).

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| backend restarts: `connection refused` to db | add/verify `depends_on.condition: service_healthy` and the healthcheck command |
| migrate shows `exited (1)` | `docker compose logs migrate`; dependency not completed blocks backend startup |
| Celery tasks never run | worker uses same broker URL & queue name; `celery -A app.tasks inspect ping` |
| Frontend 502 on `/api` | Nginx `proxy_pass` must use the Compose service name `backend` |
