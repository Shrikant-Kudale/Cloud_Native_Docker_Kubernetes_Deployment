import os


def _secret(name: str, default: str = "") -> str:
    path = os.getenv(f"{name}_FILE")
    if path and os.path.exists(path):
        with open(path, encoding="utf-8") as fh:
            return fh.read().strip()
    return os.getenv(name, default)


DB_HOST = os.getenv("DATABASE_HOST", "localhost")
DB_NAME = os.getenv("DATABASE_NAME", "appdb")
DB_USER = os.getenv("DATABASE_USER", "app")
DB_PASSWORD = _secret("DATABASE_PASSWORD")
REDIS_URL = os.getenv("REDIS_URL", "redis://localhost:6379/0")
BROKER_URL = os.getenv("CELERY_BROKER_URL", "redis://localhost:6379/1")

DSN = f"host={DB_HOST} dbname={DB_NAME} user={DB_USER} password={DB_PASSWORD}"
