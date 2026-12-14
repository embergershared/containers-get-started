"""Settings for the worker, read from environment variables in one place."""

import os
from collections.abc import Mapping
from dataclasses import dataclass

DEFAULT_TIMEOUT_SECONDS = 10.0
DEFAULT_LOG_LEVEL = "INFO"


@dataclass(frozen=True)
class Settings:
    api_url: str
    timeout_seconds: float
    log_level: str


def load(env: Mapping[str, str] = os.environ) -> Settings:
    """Build the settings from the environment; a missing or bad value fails at start-up."""
    api_url = env.get("API_URL", "").rstrip("/")
    if not api_url:
        raise ValueError("API_URL is required, for example http://localhost:8080")

    raw_timeout = env.get("TIMEOUT_SECONDS", str(DEFAULT_TIMEOUT_SECONDS))
    try:
        timeout_seconds = float(raw_timeout)
    except ValueError as error:
        raise ValueError(f"TIMEOUT_SECONDS must be a number, got '{raw_timeout}'") from error

    return Settings(
        api_url=api_url,
        timeout_seconds=timeout_seconds,
        log_level=env.get("LOG_LEVEL", DEFAULT_LOG_LEVEL).upper(),
    )
