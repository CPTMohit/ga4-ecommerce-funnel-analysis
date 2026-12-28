"""Unit tests for BigQuery safety configuration."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest

PROJECT_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(PROJECT_ROOT / "scripts"))

from bq_utils import MAX_BYTES_BILLED, make_query_job_config


def test_default_query_cap_is_1gb() -> None:
    assert MAX_BYTES_BILLED == 1_000_000_000
    config = make_query_job_config()
    assert config.maximum_bytes_billed == 1_000_000_000
    assert config.dry_run is False


def test_dry_run_disables_cache() -> None:
    config = make_query_job_config(dry_run=True)
    assert config.dry_run is True
    assert config.use_query_cache is False
    assert config.maximum_bytes_billed == 1_000_000_000


def test_rejects_cap_above_1gb() -> None:
    with pytest.raises(ValueError):
        make_query_job_config(maximum_bytes_billed=MAX_BYTES_BILLED + 1)


def test_gitignore_protects_secrets() -> None:
    gitignore = (PROJECT_ROOT / ".gitignore").read_text(encoding="utf-8")
    assert ".env" in gitignore
    assert "*.json" in gitignore
    assert "keys/" in gitignore
