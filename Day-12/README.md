# Day 12 — Ingress Controllers & the Kubernetes Gateway API

**Date:** 2026-02-12

## Objective
Expose HTTP(S) services with TLS from cert-manager, path/host routing and rate limiting, using both classic Ingress and the role-oriented Gateway API.

## Architecture deep-dive
- **Ingress** (networking.k8s.io/v1): single resource, controller-specific annotations for everything beyond host/path routing. Controllers: ingress-nginx, Traefik, HAProxy, AWS ALB.
- **Gateway API** (GA v1): separates roles —
  - `GatewayClass` (infra provider: Envoy Gateway, Istio, Cilium, GKE, NGINX Gateway Fabric),
  - `Gateway` (platform team: listeners, ports, TLS, allowed namespaces),
  - `HTTPRoute`/`GRPCRoute`/`TLSRoute` (app teams: matches, filters, weighted backends),
  - `ReferenceGrant` for cross-namespace references.
- **Advantages:** typed fields instead of annotations (header matching, URL rewrite, request mirroring, traffic splitting), portability, delegated ownership.
- **TLS:** cert-manager `ClusterIssuer` (ACME HTTP-01/DNS-01) issues Certificates stored in Secrets referenced by Gateway listeners.
- **Rate limiting:** ingress-nginx `limit-rps` annotations; Gateway API has no standard rate limit yet — use implementation policies (Envoy Gateway `BackendTrafficPolicy`).

## Files
`cert-manager-clusterissuer.yaml`, `gatewayclass.yaml`, `gateway.yaml`, `httproute.yaml`, `rate-limit-policy.yaml`, `ingress-nginx.yaml`, `migrate_ingress_to_gateway.md`

## CLI cheat-sheet
```bash
helm install eg oci://docker.io/envoyproxy/gateway-helm -n envoy-gateway-system --create-namespace
kubectl get gatewayclass,gateway,httproute -A
kubectl describe gateway edge -n infra
kubectl get certificate,certificaterequest,order,challenge -A
curl -vk --resolve shop.example.com:443:<LB_IP> https://shop.example.com/api/orders
```

## Real-world production use cases
1. **Multi-tenant platform** — platform team owns Gateway/TLS, product teams own HTTPRoutes in their namespaces.
2. **Progressive delivery** — weighted `backendRefs` 90/10 for canaries.
3. **API protection** — per-client-IP rate limits blunt scraping & credential stuffing.

## Security & performance trade-offs
- Wildcard certs reduce issuance but widen blast radius; prefer per-host certs with DNS-01 for wildcards only when needed.
- `allowedRoutes.namespaces` must be restricted (selector) or any namespace can bind to your Gateway.
- ingress-nginx is in maintenance mode — plan migration to Gateway API.
- L7 rate limiting in-cluster is per-proxy-replica unless a global rate-limit service (Redis) is used.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Certificate `Pending` | `kubectl describe challenge`; DNS/HTTP-01 reachability, rate limits (LE: 5 duplicates/week) |
| HTTPRoute `Accepted=False` | parentRef name/namespace wrong or listener `allowedRoutes` mismatch |
| 404 from gateway | hostname mismatch, path type, or backend Service port |
| 503 `no healthy upstream` | endpoints not Ready, wrong port name |
