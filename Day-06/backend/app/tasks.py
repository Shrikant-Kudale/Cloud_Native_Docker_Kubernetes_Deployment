import psycopg
from celery import Celery

from app.config import BROKER_URL, DSN

celery_app = Celery("tasks", broker=BROKER_URL, backend=BROKER_URL)


@celery_app.task(name="app.tasks.add")
def add(x: int, y: int) -> int:
    return x + y


@celery_app.task(name="app.tasks.mark_done")
def mark_done(task_id: int) -> bool:
    with psycopg.connect(DSN) as conn:
        cur = conn.execute("UPDATE tasks SET done = TRUE WHERE id = %s", (task_id,))
        conn.commit()
        return cur.rowcount == 1


# Allow `celery -A app.tasks worker`
app = celery_app
