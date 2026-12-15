"""The *before* app of demo 9: work orders, written for one server that never goes away.

It works, and it has on purpose the usual habits that a container punishes:
  1. settings in a file next to the code (settings.ini)
  2. logs in a file on the server
  3. data in a file on the server's disk
  4. no health endpoint
  5. nothing done when it is asked to stop
Do not copy it: src/workorders_after is the same app, changed for containers.

Endpoints:
  GET  /             who answers: service, site and host name
  GET  /work-orders  all work orders
  POST /work-orders  add one: {"title": "Replace meter"}
"""

import configparser
import json
import logging
import socket
import threading
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

SERVICE_NAME = "workorders"
BIND_ADDRESS = "0.0.0.0"
APP_FOLDER = Path(__file__).parent
SETTINGS_FILE = APP_FOLDER / "settings.ini"

logger = logging.getLogger(SERVICE_NAME)


def create_server(settings_file: Path = SETTINGS_FILE) -> ThreadingHTTPServer:
    settings = configparser.ConfigParser()
    with settings_file.open(encoding="utf-8") as file:
        settings.read_file(file)
    folder = settings_file.parent
    site_name = settings["server"]["site_name"]
    data_file = folder / settings["storage"]["data_file"]
    log_file = folder / settings["storage"]["log_file"]

    data_file.parent.mkdir(parents=True, exist_ok=True)
    log_file.parent.mkdir(parents=True, exist_ok=True)
    handler = logging.FileHandler(log_file, encoding="utf-8")
    handler.setFormatter(logging.Formatter("%(asctime)s %(levelname)s %(name)s %(message)s"))
    logger.handlers = [handler]
    logger.setLevel(logging.INFO)

    write_lock = threading.Lock()

    def read_orders() -> list[dict]:
        if not data_file.exists():
            return []
        return json.loads(data_file.read_text(encoding="utf-8"))

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            if self.path == "/":
                self._send(HTTPStatus.OK, {
                    "service": SERVICE_NAME, "site": site_name, "host": socket.gethostname(),
                })
            elif self.path == "/work-orders":
                self._send(HTTPStatus.OK, {"workOrders": read_orders()})
            else:
                self._send(HTTPStatus.NOT_FOUND, {"error": f"no route for {self.path}"})

        def do_POST(self) -> None:
            if self.path != "/work-orders":
                self._send(HTTPStatus.NOT_FOUND, {"error": f"no route for {self.path}"})
                return
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            with write_lock:
                orders = read_orders()
                order = {"id": len(orders) + 1, "title": body["title"]}
                data_file.write_text(json.dumps([*orders, order]), encoding="utf-8")
            logger.info("Added work order %s.", order["id"])
            self._send(HTTPStatus.CREATED, order)

        def _send(self, status: HTTPStatus, body: dict) -> None:
            payload = json.dumps(body).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, format: str, *args) -> None:
            logger.info("%s %s", self.address_string(), format % args)

    return ThreadingHTTPServer((BIND_ADDRESS, settings.getint("server", "port")), Handler)


def main() -> None:
    server = create_server()
    logger.info("Listening on port %s.", server.server_address[1])
    server.serve_forever()
