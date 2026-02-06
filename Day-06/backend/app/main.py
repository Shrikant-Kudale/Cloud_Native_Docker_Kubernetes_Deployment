import json

import psycopg
import redis
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

from app.config import DSN, REDIS_URL
from app.tasks import mark_done

app = FastAPI(title="fullstack-backend")
cache = redis.Redis.from_url(REDIS_URL, decode_responses=True)


class TaskIn(BaseModel):
    title: str


@app.get("/healthz")
def healthz():
    with psycopg.connect(DSN, connect_timeout=2) as conn:
        conn.execute("SELECT 1")
    cache.ping()
    return {"status": "ok"}


@app.get("/api/tasks")
def list_tasks():
    cached = cache.get("tasks:all")
    if cached:
        return json.loads(cached)
    with psycopg.connect(DSN) as conn:
        rows = conn.execute("SELECT id, title, done FROM tasks ORDER BY id").fetchall()
    data = [{"id": r[0], "title": r[1], "done": r[2]} for r in rows]
    cache.setex("tasks:all", 10, json.dumps(data))
    return data


@app.post("/api/tasks", status_code=201)
def create_task(body: TaskIn):
    with psycopg.connect(DSN) as conn:
        row = conn.execute("INSERT INTO tasks (title) VALUES (%s) RETURNING id", (body.title,)).fetchone()
        conn.commit()
    cache.delete("tasks:all")
    return {"id": row[0], "title": body.title, "done": False}


@app.post("/api/tasks/{task_id}/complete", status_code=202)
def complete(task_id: int):
    if task_id < 1:
        raise HTTPException(400, "invalid id")
    mark_done.delay(task_id)
    cache.delete("tasks:all")
    return {"queued": True}
