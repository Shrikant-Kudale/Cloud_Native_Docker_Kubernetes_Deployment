import json
import os

import psycopg
import redis
from fastapi import FastAPI, HTTPException, Response
from prometheus_client import CONTENT_TYPE_LATEST, generate_latest

DSN = (
    f"host={os.getenv('DB_HOST', 'postgres')} dbname={os.getenv('DB_NAME', 'shop')} "
    f"user={os.getenv('DB_USER', 'shop')} password={os.getenv('DB_PASSWORD', 'shop-dev-password')}"
)
r = redis.Redis.from_url(os.getenv("REDIS_URL", "redis://redis:6379/0"), decode_responses=True)
app = FastAPI(title="inventory")


@app.on_event("startup")
def startup():
    try:
        with psycopg.connect(DSN) as conn:
            conn.execute("CREATE TABLE IF NOT EXISTS stock (sku TEXT PRIMARY KEY, available INT NOT NULL CHECK (available >= 0))")
            conn.execute(
                "INSERT INTO stock (sku, available) VALUES ('SKU-1', 100), ('SKU-2', 25), ('SKU-3', 0) ON CONFLICT DO NOTHING"
            )
            conn.commit()
    except Exception as exc:
        print(f"db init failed: {exc}", flush=True)


@app.get("/healthz")
def healthz():
    with psycopg.connect(DSN, connect_timeout=2) as conn:
        conn.execute("SELECT 1")
    return {"ok": True}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/stock/{sku}")
def stock(sku: str):
    cached = r.get(f"stock:{sku}")
    if cached:
        return json.loads(cached)
    with psycopg.connect(DSN) as conn:
        row = conn.execute("SELECT available FROM stock WHERE sku=%s", (sku,)).fetchone()
    if not row:
        raise HTTPException(404, "unknown sku")
    data = {"sku": sku, "available": row[0]}
    r.setex(f"stock:{sku}", 5, json.dumps(data))
    return data


@app.post("/reserve")
def reserve(body: dict):
    sku, qty = body["sku"], int(body["qty"])
    with psycopg.connect(DSN) as conn:
        cur = conn.execute(
            "UPDATE stock SET available = available - %s WHERE sku=%s AND available >= %s", (qty, sku, qty)
        )
        conn.commit()
    if cur.rowcount == 0:
        raise HTTPException(409, "insufficient stock")
    r.delete(f"stock:{sku}")
    return {"reserved": qty, "sku": sku}
