"""Settings for the app, read from environment variables in one place."""

import os
from collections.abc import Mapping
from dataclasses import dataclass
from pathlib import Path

DEFAULT_PORT = 8080
DEFAULT_SITE_NAME = "local"
DEFAULT_LOG_LEVEL = "INFO"


@dataclass(frozen=True)
class Settings:
    port: int
    site_name: str
    database_path: Path
    log_level: str


def load(env: Mapping[str, str] = os.environ) -> Settings:
    """Build the settings from the environment; a missing or bad value fails at start-up."""
    database_path = env.get("DATABASE_PATH", "")
    if not database_path:
        # No default: data kept at a place nobody chose is data lost with the container.
        raise ValueError("DATABASE_PATH is required, for example /data/workorders.db on a volume")

    raw_port = env.get("PORT", str(DEFAULT_PORT))
    try:
        port = int(raw_port)
    except ValueError as error:
        raise ValueError(f"PORT must be a number, got '{raw_port}'") from error

    return Settings(
        port=port,
        site_name=env.get("SITE_NAME", DEFAULT_SITE_NAME),
        database_path=Path(database_path),
        log_level=env.get("LOG_LEVEL", DEFAULT_LOG_LEVEL).upper(),
    )
