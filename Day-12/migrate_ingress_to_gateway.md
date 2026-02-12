# Ingress → Gateway API migration notes

| Ingress concept | Gateway API equivalent |
|---|---|
| `ingressClassName` | `Gateway.spec.gatewayClassName` |
| `spec.tls` | `Gateway.listeners[].tls.certificateRefs` |
| `rules[].host` | `HTTPRoute.spec.hostnames` |
| `paths[].path/pathType` | `matches[].path.type/value` |
| `rewrite-target` annotation | `URLRewrite` filter |
| `ssl-redirect` annotation | `RequestRedirect` filter on port 80 route |
| `canary-weight` annotation | `backendRefs[].weight` |
| `limit-rps` annotation | implementation `BackendTrafficPolicy` / `RateLimitPolicy` |

Tooling: `ingress2gateway print --providers ingress-nginx` converts existing manifests.
Rollout plan: deploy Gateway side-by-side → mirror with weighted DNS → cut over → remove Ingress.
