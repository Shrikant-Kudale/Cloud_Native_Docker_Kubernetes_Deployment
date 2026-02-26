import os
import socket

from fastapi import FastAPI

app = FastAPI()


@app.get("/")
def root():
    return {"service": "serverless-api", "host": socket.gethostname(), "revision": os.getenv("K_REVISION", os.getenv("ECS_CONTAINER_METADATA_URI_V4", "local"))}


@app.get("/healthz")
def healthz():
    return {"ok": True}
