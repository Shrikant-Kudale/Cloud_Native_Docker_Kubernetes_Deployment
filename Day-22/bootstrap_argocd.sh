#!/usr/bin/env bash
# Install ArgoCD and bootstrap the app-of-apps. Requires kubectl + helm.
set -euo pipefail
helm repo add argo https://argoproj.github.io/argo-helm && helm repo update
helm upgrade --install argocd argo/argo-cd -n argocd --create-namespace \
  --set configs.params."server\.insecure"=true \
  --set controller.replicas=1
helm upgrade --install argo-rollouts argo/argo-rollouts -n argo-rollouts --create-namespace --set dashboard.enabled=true

kubectl -n argocd rollout status deploy/argocd-server --timeout=300s
kubectl apply -f appproject.yaml
kubectl apply -f applicationset.yaml
echo "Initial admin password:"
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
echo "UI: kubectl -n argocd port-forward svc/argocd-server 8080:80"
