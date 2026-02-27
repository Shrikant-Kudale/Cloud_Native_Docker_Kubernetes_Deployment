import os

from fastapi import FastAPI

app = FastAPI(title="api")


@app.get("/healthz")
def healthz():
    return {"status": "ok"}


@app.get("/version")
def version():
    return {"version": os.getenv("APP_VERSION", "dev"), "region": os.getenv("REGION", "local")}
