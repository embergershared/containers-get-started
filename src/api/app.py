"""A small HTTP API: the long-running *service* of the demos.

Endpoints:
  GET /              who answers: service, version, site and host name
  GET /api/readings  all meter readings in one response
  GET /healthz       liveness: the process is up
  GET /readyz        readiness: the process accepts traffic (503 while stopping)
"""

import json
import logging
import signal
import socket
import sys
import threading
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from . import config
from .data import SAMPLE_READINGS

SERVICE_NAME = "readings-api"
BIND_ADDRESS = "0.0.0.0"
# A connection that sends nothing is dropped after this long, so it cannot hold up a shutdown.
IDLE_CONNECTION_TIMEOUT_SECONDS = 5

logger = logging.getLogger(SERVICE_NAME)


class GracefulHTTPServer(ThreadingHTTPServer):
    """Waits for the requests in flight when it closes, instead of dropping them."""

    daemon_threads = False


def create_server(settings: config.Settings, ready: threading.Event) -> ThreadingHTTPServer:
    """Create the HTTP server. `ready` drives the readiness endpoint."""

    class Handler(BaseHTTPRequestHandler):
        timeout = IDLE_CONNECTION_TIMEOUT_SECONDS

        def do_GET(self) -> None:
            if self.path == "/":
                self._send(HTTPStatus.OK, {
                    "service": SERVICE_NAME,
                    "version": settings.version,
                    "site": settings.site_name,
                    "host": socket.gethostname(),
                })
            elif self.path == "/api/readings":
                self._send(HTTPStatus.OK, {"readings": SAMPLE_READINGS})
            elif self.path == "/healthz":
                self._send(HTTPStatus.OK, {"status": "alive"})
            elif self.path == "/readyz":
                if ready.is_set():
                    self._send(HTTPStatus.OK, {"status": "ready"})
                else:
                    self._send(HTTPStatus.SERVICE_UNAVAILABLE, {"status": "stopping"})
            else:
                self._send(HTTPStatus.NOT_FOUND, {"error": f"no route for {self.path}"})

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
    server = create_server(settings, ready)

    def stop(signum, _frame) -> None:
        # The platform sends SIGTERM before it removes a container: stop taking
        # traffic, finish the requests in flight, then exit.
        logger.info("Received %s, shutting down.", signal.Signals(signum).name)
        ready.clear()
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)

    ready.set()
    logger.info(
        "Listening on port %s (version %s, site %s).",
        settings.port, settings.version, settings.site_name,
    )
    server.serve_forever()
    server.server_close()
    logger.info("Stopped.")
