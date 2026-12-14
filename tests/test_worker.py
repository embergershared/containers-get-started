import os
import threading
import unittest
from unittest import mock

from api import config as api_config
from api.app import create_server
from worker import config, job

ANY_FREE_PORT = 0
CLOSED_PORT_URL = "http://127.0.0.1:9"


class SummarizeTests(unittest.TestCase):
    def test_summary_counts_totals_and_names_the_highest_meter(self) -> None:
        readings = [{"meterId": "A", "kwh": 1.5}, {"meterId": "B", "kwh": 4.0}, {"meterId": "C", "kwh": 2.5}]
        self.assertEqual(job.summarize(readings), {"meters": 3, "totalKwh": 8.0, "highestMeter": "B"})

    def test_no_readings_is_an_error(self) -> None:
        with self.assertRaisesRegex(ValueError, "no readings"):
            job.summarize([])


class WorkerConfigTests(unittest.TestCase):
    def test_api_url_is_required(self) -> None:
        with self.assertRaisesRegex(ValueError, "API_URL is required"):
            config.load({})

    def test_trailing_slash_is_removed(self) -> None:
        self.assertEqual(config.load({"API_URL": "http://api:8080/"}).api_url, "http://api:8080")

    def test_bad_timeout_fails_loudly(self) -> None:
        with self.assertRaisesRegex(ValueError, "TIMEOUT_SECONDS must be a number"):
            config.load({"API_URL": "http://api:8080", "TIMEOUT_SECONDS": "soon"})


class JobRunTests(unittest.TestCase):
    def run_job(self, env: dict) -> int:
        with mock.patch.dict(os.environ, env, clear=True):
            return job.main()

    def test_job_exits_zero_against_a_running_api(self) -> None:
        ready = threading.Event()
        ready.set()
        server = create_server(api_config.load({"PORT": str(ANY_FREE_PORT)}), ready)
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            url = f"http://127.0.0.1:{server.server_address[1]}"
            self.assertEqual(self.run_job({"API_URL": url}), job.EXIT_OK)
        finally:
            server.shutdown()
            server.server_close()
            thread.join()

    def test_job_exits_non_zero_when_the_api_is_unreachable(self) -> None:
        self.assertEqual(self.run_job({"API_URL": CLOSED_PORT_URL, "TIMEOUT_SECONDS": "2"}), job.EXIT_FAILED)

    def test_job_exits_non_zero_without_settings(self) -> None:
        self.assertEqual(self.run_job({}), job.EXIT_FAILED)


if __name__ == "__main__":
    unittest.main()
