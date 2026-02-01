# Day 01 — Container Internals: Linux Namespaces, cgroups v2 & UnionFS

**Date:** 2026-02-01

## Objective
Understand that a container is *not* a lightweight VM: it is an ordinary Linux process wrapped in namespaces (what it can see), cgroups (what it can use) and a layered root filesystem (what it can read/write).

## Architecture deep-dive
| Primitive | Isolates | Kernel interface |
|---|---|---|
| `pid` namespace | Process tree (PID 1 inside, arbitrary PID outside) | `clone(CLONE_NEWPID)`, `unshare -p` |
| `net` namespace | Interfaces, routes, iptables, sockets | `ip netns`, veth pairs |
| `mnt` namespace | Mount table (own `/`) | `pivot_root`, `mount --make-rprivate` |
| `uts` namespace | Hostname / domain name | `sethostname` |
| `ipc` namespace | SysV IPC, POSIX message queues | `ipcs` |
| `user` namespace | UID/GID mapping (rootless containers) | `/proc/<pid>/uid_map` |
| cgroup v2 | CPU, memory, IO, PIDs limits (single unified hierarchy) | `/sys/fs/cgroup` |
| OverlayFS | Layered, copy-on-write filesystem | `mount -t overlay` |

**Runtime stack:** `docker CLI → dockerd → containerd → containerd-shim-runc-v2 → runc → your process`. `runc` reads an OCI *runtime bundle* (`config.json` + `rootfs/`) and performs `clone`, `pivot_root`, cgroup setup, capability drop and `execve`.

**OCI specs:** Image spec (layers + manifest + config), Runtime spec (`config.json`), Distribution spec (registry API). See `oci_config.json`.

## Files in this folder
- `inspect_namespaces.sh` — list and enter namespaces of a running container.
- `cgroup_v2_demo.sh` — create a cgroup, cap memory/CPU/PIDs, observe OOM and throttling.
- `unionfs_overlay_demo.sh` — build an overlay mount by hand (lower/upper/work/merged).
- `oci_config.json` — annotated minimal OCI runtime spec used with `runc run`.

## CLI cheat-sheet
```bash
docker inspect -f '{{.State.Pid}}' web            # host PID of container
sudo ls -l /proc/<PID>/ns                          # namespace inode links
sudo nsenter -t <PID> -n ip addr                   # run `ip addr` in its netns
sudo unshare --fork --pid --mount-proc bash        # new PID ns shell
stat -fc %T /sys/fs/cgroup                         # "cgroup2fs" => v2
systemd-cgls                                       # cgroup tree
docker run --memory=128m --cpus=0.5 --pids-limit=64 alpine sh
```

## Real-world production use cases
1. **Noisy-neighbour control** — Kubernetes translates `resources.limits` to cgroup v2 `memory.max` and `cpu.max`; understanding this explains OOMKills and CPU throttling.
2. **Rootless CI runners** — user namespaces let build agents run without host root.
3. **Forensics** — `nsenter` into a compromised pod's netns to capture traffic without modifying the image.

## Security & performance trade-offs
- Containers share the host kernel: a kernel CVE is a container-escape risk. Mitigate with seccomp, user namespaces, gVisor/Kata for untrusted code.
- cgroup v2 `memory.high` throttles before `memory.max` kills; prefer it for latency-sensitive services.
- OverlayFS copy-up makes first-write to large files slow; keep write-heavy paths on volumes.

## Troubleshooting runbook
| Symptom | Diagnosis | Fix |
|---|---|---|
| `exit 137` | `dmesg \| grep -i oom`, `memory.events` | raise `memory.max` or fix leak |
| App sees all host CPUs | Reads `/proc/cpuinfo` not cgroup | use `GOMAXPROCS`/`-XX:ActiveProcessorCount` |
| `operation not permitted` on mount | missing `CAP_SYS_ADMIN` / seccomp | run demos with `sudo` on a lab VM |
