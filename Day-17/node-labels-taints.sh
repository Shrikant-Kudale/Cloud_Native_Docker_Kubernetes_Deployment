#!/usr/bin/env bash
# Prepare node pools for the scheduling demos. Adjust node names to your cluster.
set -euo pipefail

# General purpose pool
for n in $(kubectl get nodes -o name | head -n 2); do
  kubectl label "$n" workload=general disktype=ssd --overwrite
done

# GPU pool: dedicated via taint + label
GPU_NODE="${GPU_NODE:-gpu-node-1}"
kubectl label node "$GPU_NODE" accelerator=nvidia-a10g workload=gpu --overwrite
kubectl taint node "$GPU_NODE" nvidia.com/gpu=present:NoSchedule --overwrite

# Spot pool
SPOT_NODE="${SPOT_NODE:-spot-node-1}"
kubectl label node "$SPOT_NODE" capacity-type=spot --overwrite
kubectl taint node "$SPOT_NODE" capacity-type=spot:NoSchedule --overwrite

kubectl get nodes -L workload,capacity-type,accelerator,topology.kubernetes.io/zone
