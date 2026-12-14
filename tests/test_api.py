import json
import socket
import threading
import time
import unittest
import urllib.error
import urllib.request

from api import config
from api.app import create_server
from api.data import SAMPLE_READINGS

ANY_FREE_PORT = 0
HANDLER_START_SECONDS = 0.3
RECEIVE_BYTES = 200


class ApiTests(unittest.TestCase):
    def setUp(self) -> None:
        settings = config.load({"PORT": str(ANY_FREE_PORT), "APP_VERSION": "1.2.3", "SITE_NAME": "test"})
        self.ready = threading.Event()
        self.ready.set()
        self.server = create_server(settings, self.ready)
        self.base_url = f"http://127.0.0.1:{self.server.server_address[1]}"
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()

    def tearDown(self) -> None:
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()

    def get(self, path: str) -> tuple[int, dict]:
        try:
            with urllib.request.urlopen(self.base_url + path) as response:
                return response.status, json.load(response)
        except urllib.error.HTTPError as error:
            return error.code, json.load(error)

    def test_root_reports_version_and_site_from_the_environment(self) -> None:
        status, body = self.get("/")
        self.assertEqual(status, 200)
        self.assertEqual(body["version"], "1.2.3")
        self.assertEqual(body["site"], "test")
        self.assertTrue(body["host"])

    def test_readings_returns_every_meter_in_one_response(self) -> None:
        status, body = self.get("/api/readings")
        self.assertEqual(status, 200)
        self.assertEqual(body["readings"], SAMPLE_READINGS)

    def test_health_is_alive(self) -> None:
        self.assertEqual(self.get("/healthz"), (200, {"status": "alive"}))

    def test_readiness_follows_the_ready_flag(self) -> None:
        self.assertEqual(self.get("/readyz"), (200, {"status": "ready"}))
        self.ready.clear()
        self.assertEqual(self.get("/readyz"), (503, {"status": "stopping"}))

    def test_unknown_path_is_not_found(self) -> None:
        status, _ = self.get("/nope")
        self.assertEqual(status, 404)


class ApiShutdownTests(unittest.TestCase):
    def test_a_request_in_flight_is_answered_before_the_server_closes(self) -> None:
        ready = threading.Event()
        ready.set()
        server = create_server(config.load({"PORT": str(ANY_FREE_PORT)}), ready)
        serving = threading.Thread(target=server.serve_forever, daemon=True)
        serving.start()

        with socket.create_connection(("127.0.0.1", server.server_address[1])) as client:
            client.sendall(b"GET /healthz HTTP/1.1\r\nHost: test\r\n")  # headers not finished yet
            time.sleep(HANDLER_START_SECONDS)

            def stop() -> None:
                server.shutdown()
                server.server_close()

            stopping = threading.Thread(target=stop)
            stopping.start()
            time.sleep(HANDLER_START_SECONDS)
            still_waiting_for_the_request = stopping.is_alive()
            client.sendall(b"\r\n")
            status_line = client.recv(RECEIVE_BYTES).split(b"\r\n")[0]

        stopping.join()
        serving.join()
        self.assertTrue(still_waiting_for_the_request, "the server closed without waiting for the request")
        self.assertIn(b"200", status_line)


class ApiConfigTests(unittest.TestCase):
    def test_defaults_apply_without_environment(self) -> None:
        settings = config.load({})
        self.assertEqual(settings.port, config.DEFAULT_PORT)
        self.assertEqual(settings.version, config.DEFAULT_VERSION)

    def test_bad_port_fails_loudly(self) -> None:
        with self.assertRaisesRegex(ValueError, "PORT must be a number"):
            config.load({"PORT": "eighty"})


if __name__ == "__main__":
    unittest.main()
