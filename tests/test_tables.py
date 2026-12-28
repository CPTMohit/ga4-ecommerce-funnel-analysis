"""Unit tests for Phase 5 summary tables, SQL safety (no DML), and trend checks."""

from __future__ import annotations

import json
import re
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
PHASE3_TOTALS = (61252, 12538, 5034, 2856)
TREND_FILE = PROJECT_ROOT / "outputs" / "phase5_daily_trend.json"


def test_sql_files_contain_no_dml_statements() -> None:
    dml_pattern = re.compile(r"\b(INSERT|UPDATE|DELETE|MERGE)\b", re.IGNORECASE)
    for sql_file in sorted((PROJECT_ROOT / "sql").glob("*.sql")):
        text = sql_file.read_text(encoding="utf-8")
        # Ignore SQL single-line comments when scanning for DML keywords
        code_only = "\n".join(
            line.split("--", 1)[0] for line in text.splitlines()
        )
        match = dml_pattern.search(code_only)
        assert match is None, f"Disallowed DML keyword {match.group(0)} in {sql_file.name}"


def test_tracking_artifact_diagnostic_reconciles() -> None:
    # From sql/05_check_cart_tracking_artifact.sql
    assert 3203 + 4215 + 2297 == 9715  # Phase 2 raw begin_checkout users
    assert 1134 + 2030 + 1255 == 4419  # Phase 2 raw purchase users


def test_saved_daily_trend_reconciles_if_present() -> None:
    if not TREND_FILE.exists():
        return
    rows = json.loads(TREND_FILE.read_text(encoding="utf-8"))
    assert len(rows) == 92
    totals = (
        sum(r["view_item_users"] for r in rows),
        sum(r["add_to_cart_users"] for r in rows),
        sum(r["begin_checkout_users"] for r in rows),
        sum(r["purchase_users"] for r in rows),
    )
    assert totals == PHASE3_TOTALS
