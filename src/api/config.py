"""Settings for the API, read from environment variables in one place."""

import os
from collections.abc import Mapping
from dataclasses import dataclass

DEFAULT_PORT = 8080
DEFAULT_VERSION = "dev"
DEFAULT_SITE_NAME = "local"
DEFAULT_LOG_LEVEL = "INFO"


@dataclass(frozen=True)
class Settings:
    port: int
    version: str
    site_name: str
    log_level: str


def load(env: Mapping[str, str] = os.environ) -> Settings:
    """Build the settings from the environment; a bad value fails at start-up."""
    raw_port = env.get("PORT", str(DEFAULT_PORT))
    try:
        port = int(raw_port)
    except ValueError as error:
        raise ValueError(f"PORT must be a number, got '{raw_port}'") from error

    return Settings(
        port=port,
        version=env.get("APP_VERSION", DEFAULT_VERSION),
        site_name=env.get("SITE_NAME", DEFAULT_SITE_NAME),
        log_level=env.get("LOG_LEVEL", DEFAULT_LOG_LEVEL).upper(),
    )
