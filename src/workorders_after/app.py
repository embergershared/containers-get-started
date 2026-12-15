"""The *after* app of demo 9: the same work orders, changed to run in a container.

What changed from src/workorders_before:
  1. settings come from environment variables (config.py)
  2. logs go to stdout
  3. data is outside the container (store.py)
  4. health endpoints say whether it is up and ready
  5. it finishes its requests when it is asked to stop

Endpoints:
  GET  /             who answers: service, site and host name
  GET  /work-orders  all work orders
  POST /work-orders  add one: {"title": "Replace meter"}
  GET  /healthz      liveness: the process is up
  GET  /readyz       readiness: not stopping, and the data can be read
"""

import json
import logging
import signal
import socket
import sqlite3
import sys
import threading
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from . import config
from .store import Store

SERVICE_NAME = "workorders"
BIND_ADDRESS = "0.0.0.0"
# A connection that sends nothing is dropped after this long, so it cannot hold up a shutdown.
IDLE_CONNECTION_TIMEOUT_SECONDS = 5
MAX_BODY_BYTES = 10_000

logger = logging.getLogger(SERVICE_NAME)


class GracefulHTTPServer(ThreadingHTTPServer):
    """Waits for the requests in flight when it closes, instead of dropping them."""

    daemon_threads = False


def create_server(settings: config.Settings, store: Store, ready: threading.Event) -> ThreadingHTTPServer:
    """Create the HTTP server. `ready` is cleared when the app is asked to stop."""

    class Handler(BaseHTTPRequestHandler):
        timeout = IDLE_CONNECTION_TIMEOUT_SECONDS

        def do_GET(self) -> None:
            if self.path == "/":
                self._send(HTTPStatus.OK, {
                    "service": SERVICE_NAME, "site": settings.site_name, "host": socket.gethostname(),
                })
            elif self.path == "/work-orders":
                self._send(HTTPStatus.OK, {"workOrders": store.all()})
            elif self.path == "/healthz":
                self._send(HTTPStatus.OK, {"status": "alive"})
            elif self.path == "/readyz":
                self._send_readiness()
            else:
                self._send(HTTPStatus.NOT_FOUND, {"error": f"no route for {self.path}"})

        def do_POST(self) -> None:
            if self.path != "/work-orders":
                self._send(HTTPStatus.NOT_FOUND, {"error": f"no route for {self.path}"})
                return
            title = self._read_title()
            if title is None:
                self._send(HTTPStatus.BAD_REQUEST, {"error": 'send {"title": "..."}'})
                return
            order = store.add(title)
            logger.info("Added work order %s.", order["id"])
            self._send(HTTPStatus.CREATED, order)

        def _read_title(self) -> str | None:
            """The title in the request's body, or None when the request is not valid."""
            try:
                length = int(self.headers.get("Content-Length", "0"))
                if not 0 < length <= MAX_BODY_BYTES:
                    return None
                title = json.loads(self.rfile.read(length))["title"]
            except (ValueError, KeyError, TypeError):
                return None
            return title.strip() or None if isinstance(title, str) else None

        def _send_readiness(self) -> None:
            if not ready.is_set():
                self._send(HTTPStatus.SERVICE_UNAVAILABLE, {"status": "stopping"})
                return
            try:
                store.check()
            except sqlite3.Error as error:
                logger.error("Not ready, the data cannot be read: %s", error)
                self._send(HTTPStatus.SERVICE_UNAVAILABLE, {"status": "no data"})
                return
            self._send(HTTPStatus.OK, {"status": "ready"})

        def _send(self, status: HTTPStatus, body: dict) -> None:
            payload = json.dumps(body).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, format: str, *args) -> None:
            # Route the access log through logging (stdout), not the default stderr writer.
            logger.info("%s %s", self.address_string(), format % args)

    return GracefulHTTPServer((BIND_ADDRESS, settings.port), Handler)


def main() -> None:
    settings = config.load()
    logging.basicConfig(
        level=settings.log_level,
        stream=sys.stdout,
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )

    ready = threading.Event()
    server = create_server(settings, Store(settings.database_path), ready)

    def stop(signum, _frame) -> None:
        logger.info("Received %s, shutting down.", signal.Signals(signum).name)
        ready.clear()
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    ready.set()
    logger.info(
        "Listening on port %s (site %s, data in %s).",
        settings.port, settings.site_name, settings.database_path,
    )
    server.serve_forever()
    server.server_close()
    logger.info("Stopped.")
