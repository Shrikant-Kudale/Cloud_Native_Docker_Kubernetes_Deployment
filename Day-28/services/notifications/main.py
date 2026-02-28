import os
import threading
import time

import redis
from fastapi import FastAPI, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, generate_latest

r = redis.Redis.from_url(os.getenv("REDIS_URL", "redis://redis:6379/0"), decode_responses=True)
STREAM, GROUP = "order-events", "notifications"
CONSUMER = os.getenv("HOSTNAME", "consumer-1")
SENT = Counter("notifications_sent_total", "Notifications sent", ["type"])
app = FastAPI(title="notifications")


def consume():
    try:
        r.xgroup_create(STREAM, GROUP, id="0", mkstream=True)
    except redis.ResponseError:
        pass  # group exists
    while True:
        try:
            for _, messages in r.xreadgroup(GROUP, CONSUMER, {STREAM: ">"}, count=10, block=5000) or []:
                for msg_id, data in messages:
                    print(f"sending confirmation to {data.get('email')} for order {data.get('order_id')}", flush=True)
                    SENT.labels(data.get("type", "unknown")).inc()
                    r.xack(STREAM, GROUP, msg_id)   # at-least-once: ack after processing
        except Exception as exc:
            print(f"consumer error: {exc}", flush=True)
            time.sleep(2)


@app.on_event("startup")
def start_consumer():
    threading.Thread(target=consume, daemon=True).start()


@app.get("/healthz")
def healthz():
    r.ping()
    return {"ok": True}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)
