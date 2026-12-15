import json
import logging
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer
from pathlib import Path

from workorders_after import config
from workorders_after.app import create_server as create_after
from workorders_after.store import Store
from workorders_before.app import create_server as create_before

ANY_FREE_PORT = 0
BEFORE_SETTINGS = f"""
[server]
port = {ANY_FREE_PORT}
site_name = test
[storage]
data_file = data/work_orders.json
log_file = logs/app.log
"""


class ServerTestCase(unittest.TestCase):
    def setUp(self) -> None:
        # Both apps share the logger name; the test run stays quiet and closes the log file.
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.addCleanup(self.close_log_files)
        self.folder = Path(folder.name)

    @staticmethod
    def close_log_files() -> None:
        logger = logging.getLogger("workorders")
        for handler in logger.handlers:
            handler.close()
        logger.handlers = []

    def start(self, server: ThreadingHTTPServer) -> str:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()

        def stop() -> None:
            server.shutdown()
            server.server_close()
            thread.join()

        self.addCleanup(stop)
        return f"http://127.0.0.1:{server.server_address[1]}"

    def call(self, url: str, body: bytes | None = None) -> tuple[int, dict]:
        try:
            with urllib.request.urlopen(urllib.request.Request(url, data=body)) as response:
                return response.status, json.load(response)
        except urllib.error.HTTPError as error:
            return error.code, json.load(error)


class BeforeTests(ServerTestCase):
    def test_orders_and_logs_are_written_next_to_the_settings_file(self) -> None:
        settings_file = self.folder / "settings.ini"
        settings_file.write_text(BEFORE_SETTINGS, encoding="utf-8")
        url = self.start(create_before(settings_file))

        self.assertEqual(self.call(f"{url}/work-orders", b'{"title": "Replace meter"}')[0], 201)
        expected = [{"id": 1, "title": "Replace meter"}]
        self.assertEqual(self.call(f"{url}/work-orders"), (200, {"workOrders": expected}))
        self.assertEqual(json.loads((self.folder / "data/work_orders.json").read_text()), expected)
        self.assertIn("Added work order 1.", (self.folder / "logs/app.log").read_text())


class AfterTests(ServerTestCase):
    def setUp(self) -> None:
        super().setUp()
        self.settings = config.load({
            "PORT": str(ANY_FREE_PORT), "SITE_NAME": "test", "DATABASE_PATH": str(self.folder / "orders.db"),
        })
        self.ready = threading.Event()
        self.ready.set()
        self.url = self.start_copy()

    def start_copy(self) -> str:
        return self.start(create_after(self.settings, Store(self.settings.database_path), self.ready))

    def test_two_copies_share_the_orders(self) -> None:
        other_url = self.start_copy()
        self.assertEqual(self.call(f"{self.url}/work-orders", b'{"title": "First"}')[0], 201)
        self.assertEqual(self.call(f"{other_url}/work-orders", b'{"title": "Second"}')[0], 201)
        expected = {"workOrders": [{"id": 1, "title": "First"}, {"id": 2, "title": "Second"}]}
        self.assertEqual(self.call(f"{self.url}/work-orders"), (200, expected))
        self.assertEqual(self.call(f"{other_url}/work-orders"), (200, expected))

    def test_a_bad_order_is_refused(self) -> None:
        for body in (b"not json", b"[]", b"{}", b'{"title": "  "}', b'{"title": 5}'):
            with self.subTest(body=body):
                self.assertEqual(self.call(f"{self.url}/work-orders", body)[0], 400)
        self.assertEqual(self.call(f"{self.url}/work-orders"), (200, {"workOrders": []}))

    def test_readiness_follows_the_stop_and_the_data(self) -> None:
        self.assertEqual(self.call(f"{self.url}/healthz"), (200, {"status": "alive"}))
        self.assertEqual(self.call(f"{self.url}/readyz"), (200, {"status": "ready"}))
        self.settings.database_path.write_bytes(b"not a database, long enough to be read as one" * 100)
        with self.assertLogs("workorders", logging.ERROR):
            self.assertEqual(self.call(f"{self.url}/readyz"), (503, {"status": "no data"}))
        self.ready.clear()
        self.assertEqual(self.call(f"{self.url}/readyz"), (503, {"status": "stopping"}))
        self.assertEqual(self.call(f"{self.url}/healthz"), (200, {"status": "alive"}))


class AfterConfigTests(unittest.TestCase):
    def test_the_place_of_the_data_is_required(self) -> None:
        with self.assertRaisesRegex(ValueError, "DATABASE_PATH is required"):
            config.load({})

    def test_a_bad_port_is_an_error(self) -> None:
        with self.assertRaisesRegex(ValueError, "PORT must be a number"):
            config.load({"DATABASE_PATH": "orders.db", "PORT": "http"})


if __name__ == "__main__":
    unittest.main()
