# Day 05 — Docker Storage: Volumes, Bind Mounts, tmpfs & Backups

**Date:** 2026-02-05

## Objective
Persist database state safely, harden containers with read-only root filesystems, and automate volume backups.

## Architecture deep-dive
| Type | Managed by | Location | Best for |
|---|---|---|---|
| Named volume | Docker | `/var/lib/docker/volumes/<name>/_data` | databases, shared state |
| Bind mount | You | any host path | dev source mounts, config files |
| `tmpfs` | Kernel (RAM) | memory | secrets scratch, caches, `/tmp` with `read_only` |
| Volume driver (NFS, local-persist, EBS plugins) | Plugin | remote | multi-host persistence |

- The container's writable layer is **ephemeral** and slow (copy-up); never store durable data there.
- **Permissions:** the UID inside the container must own the volume path. The postgres image entrypoint chowns `PGDATA`; custom apps often need an init step or `user:` mapping.
- **Read-only root FS** (`read_only: true`) + `tmpfs` for `/tmp`, `/run` blocks malware persistence and forces explicit write paths.
- **Consistent backups** need either quiescing the DB (`pg_dump`) or a filesystem snapshot (LVM/ZFS/EBS); copying live PGDATA files is unsafe.

## Files
`docker-compose.yml`, `init.sql`, `backup_volume.sh`, `restore_volume.sh`, `snapshot_cron.sh`

## CLI cheat-sheet
```bash
docker volume create pgdata
docker volume inspect pgdata
docker run --rm -v pgdata:/data -v $PWD:/backup alpine tar czf /backup/pgdata.tgz -C /data .
docker run --rm --read-only --tmpfs /tmp alpine touch /etc/x   # fails (read-only)
docker volume prune --filter "label!=keep"
docker system df -v
```

## Real-world production use cases
1. **Postgres on a single VM** with nightly `pg_dump` + weekly raw-volume tarball shipped to S3.
2. **Immutable web tier** — `read_only` + tmpfs means a compromised container cannot drop a webshell.
3. **Blue/green DB migrations** — restore a volume snapshot into a clone stack for rehearsal.

## Security & performance trade-offs
- Bind mounts expose host paths; a mis-mounted `/` or `docker.sock` equals root on the host.
- `tmpfs` consumes RAM; always set `size=`.
- Overlay2 on slow disks hurts write IOPS; use volumes on SSD with `noatime`.
- Named volumes survive `docker compose down` but not `down -v`.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `initdb: directory exists but is not empty` | volume has leftover data/`lost+found`; use a `PGDATA` subdirectory |
| `permission denied` on bind mount | match UID/GID (`chown 999:999`) or use `:z` on SELinux |
| Disk full | `docker system df`, prune dangling volumes/images, rotate json-file logs |
| Data lost after redeploy | confirm volume name unchanged (Compose project prefix!) |
