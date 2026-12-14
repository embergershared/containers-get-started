"""A small batch worker: the run-to-completion *job* of the demos.

It reads all meter readings from the API in one request, logs a summary, and
exits: 0 when the work is done, 1 when it failed. A job is judged by its exit
code, where a service is judged by its health endpoints.
"""

import json
import logging
import sys
import urllib.error
import urllib.request

from . import config

JOB_NAME = "readings-summary"
EXIT_OK = 0
EXIT_FAILED = 1

logger = logging.getLogger(JOB_NAME)


def fetch_readings(api_url: str, timeout_seconds: float) -> list[dict]:
    """Get every reading in one grouped request (never one request per meter)."""
    with urllib.request.urlopen(f"{api_url}/api/readings", timeout=timeout_seconds) as response:
        return json.load(response)["readings"]


def summarize(readings: list[dict]) -> dict:
    """Count the meters, total their energy and name the highest one."""
    if not readings:
        raise ValueError("no readings to summarize")
    highest = max(readings, key=lambda reading: reading["kwh"])
    return {
        "meters": len(readings),
        "totalKwh": round(sum(reading["kwh"] for reading in readings), 1),
        "highestMeter": highest["meterId"],
    }


def main() -> int:
    logging.basicConfig(
        level=logging.INFO,
        stream=sys.stdout,
        format="%(asctime)s %(levelname)s %(name)s %(message)s",
    )
    try:
        settings = config.load()
        logger.setLevel(settings.log_level)
        logger.info("Reading from %s.", settings.api_url)
        summary = summarize(fetch_readings(settings.api_url, settings.timeout_seconds))
    except (ValueError, KeyError, urllib.error.URLError, TimeoutError) as error:
        logger.error("Job failed: %s", error)
        return EXIT_FAILED

    logger.info(
        "Summary: %s meters, %s kWh in total, highest is %s.",
        summary["meters"], summary["totalKwh"], summary["highestMeter"],
    )
    return EXIT_OK
