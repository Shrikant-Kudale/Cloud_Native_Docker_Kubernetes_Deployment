#!/usr/bin/env bash
set -euo pipefail
istioctl install --set profile=default --set meshConfig.accessLogFile=/dev/stdout \
  --set meshConfig.defaultConfig.holdApplicationUntilProxyStarts=true -y
kubectl create ns shop --dry-run=client -o yaml | kubectl apply -f -
kubectl label ns shop istio-injection=enabled --overwrite
kubectl apply -f peer-authentication.yaml -f authorization-policy.yaml -f destination-rule.yaml -f virtual-service-canary.yaml
istioctl analyze -n shop
