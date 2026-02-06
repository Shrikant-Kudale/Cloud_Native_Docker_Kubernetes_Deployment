import psycopg

from app.config import DSN

DDL = """
CREATE TABLE IF NOT EXISTS tasks (
    id SERIAL PRIMARY KEY,
    title TEXT NOT NULL,
    done BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
"""

if __name__ == "__main__":
    with psycopg.connect(DSN) as conn:
        conn.execute(DDL)
        conn.commit()
    print("migration complete", flush=True)
