#!/usr/bin/env bash
set -euo pipefail
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo add open-telemetry https://open-telemetry.github.io/opentelemetry-helm-charts
helm repo update

helm upgrade --install kps prometheus-community/kube-prometheus-stack -n monitoring --create-namespace \
  --set prometheus.prometheusSpec.serviceMonitorSelectorNilUsesHelmValues=false \
  --set prometheus.prometheusSpec.retention=15d
helm upgrade --install loki grafana/loki -n monitoring --set deploymentMode=SingleBinary --set loki.auth_enabled=false \
  --set loki.commonConfig.replication_factor=1 --set loki.storage.type=filesystem
helm upgrade --install tempo grafana/tempo -n monitoring
helm upgrade --install alloy grafana/alloy -n monitoring --set-file alloy.configMap.content=loki-alloy-config.alloy

kubectl apply -f otel-collector-deployment.yaml -f servicemonitor.yaml -f prometheusrule-slo.yaml
