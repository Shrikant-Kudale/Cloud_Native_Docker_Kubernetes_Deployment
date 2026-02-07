# Docker Bench / CIS Docker Benchmark Checklist

Run the audit:
```bash
git clone https://github.com/docker/docker-bench-security.git
cd docker-bench-security && sudo ./docker-bench-security.sh -c container_images,container_runtime
```

| CIS ID | Control | Evidence / Command | Status |
|---|---|---|---|
| 2.1 | Network traffic restricted between containers on default bridge | `"icc": false` in daemon.json | ☐ |
| 2.8 | User namespace support enabled | `"userns-remap": "default"` | ☐ |
| 2.14 | Live restore enabled | `"live-restore": true` | ☐ |
| 4.1 | Container user is not root | `docker inspect -f '{{.Config.User}}'` | ☐ |
| 4.6 | HEALTHCHECK present | `docker inspect -f '{{.Config.Healthcheck}}'` | ☐ |
| 5.3 | Linux kernel capabilities restricted | `cap_drop: ALL` | ☐ |
| 5.4 | No privileged containers | `--privileged` absent | ☐ |
| 5.10 | Memory limit set | `mem_limit` | ☐ |
| 5.11 | CPU priority set | `cpus` / `cpu_shares` | ☐ |
| 5.12 | Root FS read-only | `read_only: true` | ☐ |
| 5.14 | Restart policy bounded | `on-failure:5` | ☐ |
| 5.25 | no-new-privileges | `security_opt` | ☐ |
| 5.28 | PIDs cgroup limit | `pids_limit` | ☐ |
| 5.31 | Docker socket not mounted | grep `docker.sock` | ☐ |
| Supply chain | Image signed and SBOM attached | `cosign verify` | ☐ |
