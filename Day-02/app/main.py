import os
import socket
import time
from fastapi import FastAPI
from pydantic import BaseModel

START = time.time()
app = FastAPI(title="fastapi-prod", version=os.getenv("APP_VERSION", "0.1.0"))


class Item(BaseModel):
    name: str
    price: float


ITEMS: dict[int, Item] = {}


@app.get("/healthz")
def healthz():
    return {"status": "ok", "uptime_s": round(time.time() - START, 1)}


@app.get("/")
def root():
    return {"service": "fastapi-prod", "host": socket.gethostname(), "uid": os.getuid()}


@app.post("/items/{item_id}", status_code=201)
def create_item(item_id: int, item: Item):
    ITEMS[item_id] = item
    return {"id": item_id, **item.model_dump()}


@app.get("/items/{item_id}")
def read_item(item_id: int):
    return ITEMS.get(item_id, {"error": "not found"})
