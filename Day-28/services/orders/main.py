import json
import os
import uuid

import httpx
import psycopg
import redis
from fastapi import FastAPI, HTTPException, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, generate_latest

DSN = (
    f"host={os.getenv('DB_HOST', 'postgres')} dbname={os.getenv('DB_NAME', 'shop')} "
    f"user={os.getenv('DB_USER', 'shop')} password={os.getenv('DB_PASSWORD', 'shop-dev-password')}"
)
INVENTORY = os.getenv("INVENTORY_URL", "http://inventory")
r = redis.Redis.from_url(os.getenv("REDIS_URL", "redis://redis:6379/0"), decode_responses=True)

app = FastAPI(title="orders")
ORDERS_CREATED = Counter("orders_created_total", "Orders created", ["status"])
REQ = Counter("http_requests_total", "Requests", ["service", "route", "status"])


def init_db():
    with psycopg.connect(DSN) as conn:
        conn.execute(
            """CREATE TABLE IF NOT EXISTS orders (
                 id UUID PRIMARY KEY, sku TEXT NOT NULL, qty INT NOT NULL,
                 email TEXT NOT NULL, status TEXT NOT NULL,
                 created_at TIMESTAMPTZ NOT NULL DEFAULT now())"""
        )
        conn.commit()


@app.on_event("startup")
def startup():
    try:
        init_db()
    except Exception as exc:  # readiness will report the failure
        print(f"db init failed: {exc}", flush=True)


@app.get("/healthz")
def healthz():
    with psycopg.connect(DSN, connect_timeout=2) as conn:
        conn.execute("SELECT 1")
    r.ping()
    return {"ok": True}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.post("/orders", status_code=201)
def create_order(body: dict):
    sku, qty, email = body.get("sku"), int(body.get("qty", 1)), body.get("email")
    if not sku or not email or qty < 1:
        raise HTTPException(400, "sku, email and qty>=1 required")

    idem = body.get("idempotency_key")
    if idem and (existing := r.get(f"idem:{idem}")):
        return json.loads(existing)

    reserve = httpx.post(f"{INVENTORY}/reserve", json={"sku": sku, "qty": qty}, timeout=2.0)
    if reserve.status_code != 200:
        ORDERS_CREATED.labels("rejected").inc()
        raise HTTPException(409, "insufficient stock")

    order_id = str(uuid.uuid4())
    with psycopg.connect(DSN) as conn:
        conn.execute(
            "INSERT INTO orders (id, sku, qty, email, status) VALUES (%s,%s,%s,%s,'CONFIRMED')",
            (order_id, sku, qty, email),
        )
        conn.commit()

    result = {"id": order_id, "sku": sku, "qty": qty, "status": "CONFIRMED"}
    r.xadd("order-events", {"type": "order.created", "order_id": order_id, "email": email, "sku": sku})
    if idem:
        r.setex(f"idem:{idem}", 3600, json.dumps(result))
    ORDERS_CREATED.labels("confirmed").inc()
    return result


@app.get("/orders/{order_id}")
def get_order(order_id: str):
    with psycopg.connect(DSN) as conn:
        row = conn.execute("SELECT id, sku, qty, status FROM orders WHERE id=%s", (order_id,)).fetchone()
    if not row:
        raise HTTPException(404, "not found")
    return {"id": str(row[0]), "sku": row[1], "qty": row[2], "status": row[3]}
