import os

import httpx
from fastapi import FastAPI, HTTPException, Response
from prometheus_client import CONTENT_TYPE_LATEST, Counter, generate_latest

ORDERS = os.getenv("ORDERS_URL", "http://orders")
INVENTORY = os.getenv("INVENTORY_URL", "http://inventory")

app = FastAPI(title="gateway")
REQ = Counter("http_requests_total", "Requests", ["service", "route", "status"])
client = httpx.AsyncClient(timeout=httpx.Timeout(3.0, connect=1.0))


@app.get("/healthz")
async def healthz():
    return {"ok": True}


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), media_type=CONTENT_TYPE_LATEST)


@app.get("/api/products/{sku}")
async def product(sku: str):
    r = await client.get(f"{INVENTORY}/stock/{sku}")
    REQ.labels("gateway", "/api/products", str(r.status_code)).inc()
    if r.status_code != 200:
        raise HTTPException(r.status_code, "inventory error")
    return r.json()


@app.post("/api/orders")
async def create_order(payload: dict):
    r = await client.post(f"{ORDERS}/orders", json=payload)
    REQ.labels("gateway", "/api/orders", str(r.status_code)).inc()
    if r.status_code >= 400:
        raise HTTPException(r.status_code, r.text)
    return r.json()
