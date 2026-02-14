# Day 14 — Persistent Storage: PV, PVC, StorageClasses & StatefulSets

**Date:** 2026-02-14

## Objective
Provision durable storage dynamically and run replicated PostgreSQL and Redis as StatefulSets.

## Architecture deep-dive
- **PV** (cluster resource) is the actual volume; **PVC** (namespaced) is a request; **StorageClass** defines the provisioner (CSI driver), parameters and `volumeBindingMode`.
- **`WaitForFirstConsumer`** delays provisioning until a Pod is scheduled so the volume is created in the right AZ (critical for EBS).
- **Reclaim policy:** `Delete` removes the backing disk with the PVC (default for dynamic); `Retain` keeps it for manual recovery (use for databases).
- **Access modes:** `ReadWriteOnce` (one node; EBS), `ReadWriteOncePod` (one Pod), `ReadOnlyMany`, `ReadWriteMany` (EFS/NFS/CephFS/Filestore).
- **StatefulSet:** stable network identity (`pod-0`, `pod-1`), ordered start/stop, per-replica PVCs via `volumeClaimTemplates` (PVCs are *not* deleted on scale-down unless `persistentVolumeClaimRetentionPolicy` says so).
- **Volume expansion:** `allowVolumeExpansion: true` then edit PVC size. **Snapshots:** `VolumeSnapshot` + `VolumeSnapshotClass`.

## Files
`storageclass.yaml`, `pvc.yaml`, `postgres-statefulset.yaml`, `redis-statefulset.yaml`, `volumesnapshot.yaml`

## CLI cheat-sheet
```bash
kubectl get sc,pv,pvc -A
kubectl patch pvc data-pg-0 -p '{"spec":{"resources":{"requests":{"storage":"50Gi"}}}}'
kubectl describe pvc data-pg-0 | grep -A5 Events
kubectl exec pg-0 -- psql -U postgres -c 'select pg_is_in_recovery()'
kubectl exec redis-0 -- redis-cli info replication
kubectl apply -f volumesnapshot.yaml && kubectl get volumesnapshot
```

## Real-world production use cases
1. **Primary/replica Postgres** for a read-heavy catalog (use an operator such as CloudNativePG/Zalando for failover in production).
2. **Redis with Sentinel-style replication** for session storage.
3. **Shared uploads** on EFS (`ReadWriteMany`) mounted by many web Pods.

## Security & performance trade-offs
- Hand-rolled StatefulSets lack automated failover/backups: prefer operators for critical DBs.
- EBS volumes are AZ-locked: a zonal outage strands the Pod; replicate across AZs at the DB layer.
- gp3 lets you set IOPS/throughput independent of size; EFS has higher latency than block storage.
- Encrypt volumes (`encrypted: "true"`, KMS key).

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| PVC `Pending` | no default StorageClass, wrong class name, CSI driver/IRSA missing, zone mismatch |
| Pod `Multi-Attach error` | RWO volume still attached to old node; wait for detach or force-delete old Pod |
| `volume node affinity conflict` | Pod scheduled in different AZ than PV; use WaitForFirstConsumer |
| StatefulSet stuck at pod-0 | pod-0 not Ready (OrderedReady); check probe/initdb |
