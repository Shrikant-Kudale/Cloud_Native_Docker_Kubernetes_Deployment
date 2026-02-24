# Day 24 — Cloud-Native Observability: Prometheus, Grafana, Loki & OpenTelemetry

**Date:** 2026-02-24

## Objective
Instrument a service for metrics, logs and traces; scrape with ServiceMonitors; define SLO-based alerts; route telemetry through an OpenTelemetry Collector.

## Architecture deep-dive
- **Metrics (Prometheus):** pull model; Prometheus Operator CRDs — `ServiceMonitor`/`PodMonitor` (what to scrape), `PrometheusRule` (recording + alert rules), `Alertmanager` (routing, inhibition, silences). Use RED (Rate/Errors/Duration) for services and USE for resources.
- **SLOs & burn rates:** alert on error-budget *burn* (multi-window multi-burn-rate, e.g. 14.4× over 1 h & 5 m) instead of raw thresholds.
- **Logs (Loki):** index only labels, store compressed chunks in object storage; collectors: Grafana Alloy / Promtail / Fluent Bit / OTel Collector. Emit **structured JSON** with `trace_id` for correlation.
- **Traces (Tempo/Jaeger):** OpenTelemetry SDK → OTLP → Collector (batch, memory_limiter, tail sampling) → backend.
- **OpenTelemetry Collector:** receivers (otlp, prometheus, filelog) → processors → exporters; run as DaemonSet (agent) + Deployment (gateway).
- **Cardinality control:** avoid unbounded labels (user_id, URL path with IDs).

## Files
`app/main.py` (instrumented FastAPI), `app/requirements.txt`, `app/Dockerfile`, `servicemonitor.yaml`, `prometheusrule-slo.yaml`, `alertmanager-config.yaml`, `otel-collector-config.yaml`, `otel-collector-deployment.yaml`, `loki-alloy-config.alloy`, `dashboards/service-red.json`, `install_stack.sh`

## CLI cheat-sheet
```bash
helm install kps prometheus-community/kube-prometheus-stack -n monitoring --create-namespace
kubectl -n monitoring port-forward svc/kps-grafana 3000:80
kubectl -n monitoring port-forward svc/kps-kube-prometheus-stack-prometheus 9090
promtool check rules prometheusrule-slo.yaml
logcli query '{app="orders"} | json | level="error"' --since=1h
curl -s localhost:8000/metrics | head
```

## Real-world production use cases
1. **Pager hygiene** — multi-burn-rate SLO alerts cut noisy pages by 60%+.
2. **Incident triage** — click from a Grafana latency spike → exemplar → trace → correlated logs.
3. **Vendor neutrality** — OTLP + Collector lets you swap backends without re-instrumenting.

## Security & performance trade-offs
- High-cardinality labels can OOM Prometheus; set `sample_limit` per ServiceMonitor.
- Tracing everything is costly: use head sampling (10%) plus tail sampling for errors/slow requests.
- Logs can leak PII/secrets — redact in the Collector (`transform` processor).
- Long retention → use Thanos/Mimir with object storage.

## Troubleshooting runbook
| Symptom | Fix |
|---|---|
| Target not discovered | ServiceMonitor `release` label must match Prometheus `serviceMonitorSelector`; port *name* must match |
| Target `DOWN` 403/401 | NetworkPolicy or auth on `/metrics` |
| Missing traces | OTLP endpoint/port (4317 gRPC, 4318 HTTP), sampler, Collector pipeline config |
| Loki `too many outstanding requests` | reduce query range/parallelism, add caching |
