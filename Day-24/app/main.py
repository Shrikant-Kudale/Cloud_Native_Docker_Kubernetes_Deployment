import logging
import os
import random
import time

from fastapi import FastAPI, Request, Response
from opentelemetry import trace
from opentelemetry.exporter.otlp.proto.grpc.trace_exporter import OTLPSpanExporter
from opentelemetry.instrumentation.fastapi import FastAPIInstrumentor
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest
from pythonjsonlogger import jsonlogger

SERVICE = os.getenv("OTEL_SERVICE_NAME", "orders")

# ---- structured JSON logging with trace correlation ----
class TraceFilter(logging.Filter):
    def filter(self, record):
        ctx = trace.get_current_span().get_span_context()
        record.trace_id = format(ctx.trace_id, "032x") if ctx.is_valid else ""
        record.span_id = format(ctx.span_id, "016x") if ctx.is_valid else ""
        record.service = SERVICE
        return True


handler = logging.StreamHandler()
handler.setFormatter(jsonlogger.JsonFormatter("%(asctime)s %(levelname)s %(service)s %(trace_id)s %(span_id)s %(message)s"))
handler.addFilter(TraceFilter())
log = logging.getLogger("app")
log.setLevel(logging.INFO)
log.addHandler(handler)

# ---- tracing ----
provider = TracerProvider(resource=Resource.create({"service.name": SERVICE}))
provider.add_span_processor(
    BatchSpanProcessor(OTLPSpanExporter(endpoint=os.getenv("OTEL_EXPORTER_OTLP_ENDPOINT", "http://otel-collector.monitoring:4317"), insecure=True))
)
trace.set_tracer_provider(provider)
tracer = trace.get_tracer(__name__)

# ---- metrics (RED) ----
REQUESTS = Counter("http_requests_total", "Total HTTP requests", ["service", "method", "route", "status"])
LATENCY = Histogram(
    "http_request_duration_seconds", "Request latency", ["service", "route"],
    buckets=(0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5),
)

app = FastAPI(title=SERVICE)
FastAPIInstrumentor.instrument_app(app)


@app.middleware("http")
async def metrics_mw(request: Request, call_next):
    start = time.perf_counter()
    response = await call_next(request)
    route = request.scope.get("route").path if request.scope.get("route") else "unmatched"
    LATENCY.labels(SERVICE, route).observe(time.perf_counter() - start)
    REQUESTS.labels(SERVICE, request.method, route, str(response.status_code)).inc()
    return response


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/healthz")
def healthz():
    return {"ok": True}


@app.get("/orders/{order_id}")
def get_order(order_id: int):
    with tracer.start_as_current_span("db.query"):
        time.sleep(random.uniform(0.005, 0.15))
    if random.random() < 0.02:
        log.error("order lookup failed", extra={"order_id": order_id})
        return Response(status_code=500)
    log.info("order fetched", extra={"order_id": order_id})
    return {"id": order_id, "status": "shipped"}
