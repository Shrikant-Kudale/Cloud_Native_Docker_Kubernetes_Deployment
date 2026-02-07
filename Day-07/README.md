# Day 07 — Container Security Hardening & Supply-Chain Signing

**Date:** 2026-02-07

## Objective
Reduce blast radius of a compromised container (capabilities, seccomp, AppArmor, read-only FS) and secure the supply chain (SBOM, vulnerability scan, Cosign signatures).

## Architecture deep-dive
1. **Capabilities:** root in a container is split into ~40 capabilities. Start from `cap_drop: ALL`, add back only what is needed (e.g. `NET_BIND_SERVICE`).
2. **Seccomp:** BPF syscall filter. Docker's default blocks ~44 syscalls; a custom allow-list (see `seccomp/app-seccomp.json`) is stricter. Generate one by tracing with `strace -c` or `oci-seccomp-bpf-hook`.
3. **AppArmor/SELinux:** MAC policies restricting file, network and capability use (see `apparmor-profile`).
4. **Other flags:** `no-new-privileges`, `read_only`, `pids_limit`, `userns-remap`, rootless Docker.
5. **Supply chain:** `syft` → SBOM (SPDX/CycloneDX) → `grype`/`trivy` scan → `cosign sign` (keyless OIDC or KMS key) → `cosign verify` in admission policy (Kyverno / Sigstore policy-controller).
6. **Docker Bench for Security** automates CIS Docker Benchmark checks (`docker-bench-security.sh`). See `docker_bench_checklist.md`.

## Files
`Dockerfile`, `app.py`, `docker-compose.hardened.yml`, `seccomp/app-seccomp.json`, `apparmor-profile`, `generate_sbom.sh`, `sign_image.sh`, `verify_image.sh`, `docker_bench_checklist.md`

## CLI cheat-sheet
```bash
docker compose -f docker-compose.hardened.yml up -d
docker exec hardened-app capsh --print
sudo apparmor_parser -r -W apparmor-profile
syft hardened-app:1.0 -o spdx-json=sbom.spdx.json
grype sbom:sbom.spdx.json --fail-on high
cosign sign --yes ghcr.io/acme/hardened-app@sha256:<digest>
cosign verify ghcr.io/acme/hardened-app:1.0 --certificate-identity-regexp '.*' --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

## Real-world production use cases
1. **Regulated workloads** (PCI-DSS 2.2, SOC 2 CC6) — evidence via CIS benchmark output + SBOM archives.
2. **Executive Order 14028 / SLSA** — attested builds with provenance and signed SBOMs.
3. **Admission gating** — only signed images from your registry run in prod.

## Security & performance trade-offs
- Strict seccomp may break runtimes using uncommon syscalls (e.g., `io_uring`, `perf_event_open`): test under load.
- Keyless signing leaks repo identity into the public Rekor log; use private Sigstore or KMS keys for sensitive repos.
- `read_only` rootfs requires auditing every write path (logs, pid files, caches).

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `Operation not permitted` after `cap_drop` | `docker run --cap-add` iteratively; check `dmesg`/audit log for denied cap |
| Process killed with SIGSYS | seccomp denial; add syscall found via `journalctl -k \| grep seccomp` |
| `bind: permission denied` on port 80 | add `NET_BIND_SERVICE` or use port ≥1024 |
| `cosign verify` no matching signatures | verify by digest, check identity/issuer flags |
