# Day 23 — Service Mesh Architecture: Istio / Linkerd Traffic & mTLS

**Date:** 2026-02-23

## Objective
Add zero-trust service-to-service security and resilient traffic management (mTLS, retries, timeouts, circuit breaking, fault injection, canary shifting) without changing application code.

## Architecture deep-dive
- **Data plane:** Envoy sidecars (Istio classic) or ambient mode (ztunnel per node for L4 mTLS + optional waypoint proxies for L7). Linkerd uses a lightweight Rust micro-proxy.
- **Control plane:** `istiod` (config distribution via xDS, CA issuing SPIFFE workload certs rotated ~24 h).
- **mTLS:** `PeerAuthentication` (`STRICT` rejects plaintext) + identity-based `AuthorizationPolicy` (principals = `cluster.local/ns/<ns>/sa/<sa>`).
- **Traffic management:** `VirtualService` (routing, weights, retries, timeouts, fault injection, mirroring) and `DestinationRule` (subsets, load balancing, connection pools, outlier detection = circuit breaker). Gateway API `HTTPRoute` is the forward path.
- **Observability:** golden metrics (rate, errors, duration) for free; distributed trace headers must still be propagated by apps.
- **Linkerd:** simpler, opt-in via annotation `linkerd.io/inject: enabled`, `Server`/`AuthorizationPolicy`, `HTTPRoute` for splits.

## Files
`namespace-injection.yaml`, `peer-authentication.yaml`, `authorization-policy.yaml`, `destination-rule.yaml`, `virtual-service-canary.yaml`, `fault-injection.yaml`, `linkerd-inject.yaml`, `install_istio.sh`

## CLI cheat-sheet
```bash
istioctl install --set profile=default -y
kubectl label ns shop istio-injection=enabled
istioctl proxy-status ; istioctl analyze -n shop
istioctl x describe pod <pod>
istioctl proxy-config clusters <pod> | grep reviews
kubectl exec <pod> -c istio-proxy -- pilot-agent request GET stats | grep outlier
linkerd check ; linkerd viz stat deploy -n shop ; linkerd viz tap deploy/orders
```

## Real-world production use cases
1. **Compliance** — mTLS everywhere with cryptographic service identity (PCI, HIPAA).
2. **Resilience** — outlier detection ejects failing pods; retries with budgets absorb transient faults.
3. **Chaos testing** — inject 5% HTTP 503 and 2 s delays in staging to verify timeouts.

## Security & performance trade-offs
- Sidecar adds ~0.5–2 ms p99 latency and ~50-100 MiB per Pod; ambient mode reduces overhead.
- Retries on non-idempotent calls cause duplicate side effects; restrict `retryOn` and use idempotency keys.
- Timeouts must nest: client timeout > retries × per-try timeout.
- Mesh upgrades require sidecar rollouts (canary the control plane with revision tags).

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| `503 UC`/`connection reset` after STRICT | client lacks sidecar (not injected) or non-mesh traffic → PERMISSIVE per-port |
| `RBAC: access denied` | AuthorizationPolicy principals/namespaces; `istioctl x authz check` |
| Traffic split ignored | DestinationRule subset labels mismatch pod labels |
| Pod stuck Init (istio-init) | CNI/iptables permissions; use Istio CNI plugin |
