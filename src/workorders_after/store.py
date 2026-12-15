"""The data of the app, outside the container: a SQLite database on a volume.

Everything the app knows about storage is in this file, so a database server can replace
SQLite without touching the rest. Each call opens its own connection: nothing is kept in
the process, and several containers on one host can share the file.
"""

import sqlite3
from contextlib import closing
from pathlib import Path

# How long a write waits for another container's write to finish.
LOCK_TIMEOUT_SECONDS = 5
CREATE_TABLE = "CREATE TABLE IF NOT EXISTS work_orders (id INTEGER PRIMARY KEY, title TEXT NOT NULL)"


class Store:
    def __init__(self, database_path: Path) -> None:
        self._path = database_path
        with closing(self._connect()) as connection, connection:
            connection.execute(CREATE_TABLE)

    def _connect(self) -> sqlite3.Connection:
        return sqlite3.connect(self._path, timeout=LOCK_TIMEOUT_SECONDS)

    def all(self) -> list[dict]:
        with closing(self._connect()) as connection:
            rows = connection.execute("SELECT id, title FROM work_orders ORDER BY id").fetchall()
        return [{"id": row[0], "title": row[1]} for row in rows]

    def add(self, title: str) -> dict:
        with closing(self._connect()) as connection, connection:
            cursor = connection.execute("INSERT INTO work_orders (title) VALUES (?)", (title,))
            return {"id": cursor.lastrowid, "title": title}

    def check(self) -> None:
        """Raise sqlite3.Error when the data cannot be read."""
        with closing(self._connect()) as connection:
            connection.execute("SELECT 1 FROM work_orders LIMIT 1").fetchone()
