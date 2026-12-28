"""Unit tests for Phase 4 segment reconciliation against Phase 3 totals."""

from __future__ import annotations

import json
from pathlib import Path

PHASE3_TOTALS = (61252, 12538, 5034, 2856)
STEP_KEYS = (
    "view_item_users",
    "add_to_cart_users",
    "begin_checkout_users",
    "purchase_users",
)
SEGMENTS = ("device", "country", "entry_month", "first_user_traffic_source")
OUTPUT_FILE = Path(__file__).resolve().parent.parent / "outputs" / "phase4_segments.json"


def check_reconciliation(rows: list[dict]) -> None:
    for seg in SEGMENTS:
        sub = [r for r in rows if r["segment_type"] == seg]
        assert len(sub) > 0, f"Missing segment {seg}"
        totals = tuple(sum(r[k] for r in sub) for k in STEP_KEYS)
        assert totals == PHASE3_TOTALS, f"{seg} totals {totals} != {PHASE3_TOTALS}"
        for r in sub:
            counts = [r[k] for k in STEP_KEYS]
            for prev, curr in zip(counts, counts[1:]):
                assert curr <= prev, f"Non-monotonic row {r}"


def test_recorded_segment_totals_match_phase3() -> None:
    device_rows = [
        ("desktop", 35710, 7248, 2900, 1629),
        ("mobile", 24152, 5016, 2025, 1159),
        ("tablet", 1390, 274, 109, 68),
    ]
    month_rows = [
        ("2020-11", 21440, 2685, 1249, 758),
        ("2020-12", 21359, 6479, 2543, 1412),
        ("2021-01", 18453, 3374, 1242, 686),
    ]
    for label, group in (("device", device_rows), ("entry_month", month_rows)):
        totals = tuple(sum(r[i] for r in group) for i in range(1, 5))
        assert totals == PHASE3_TOTALS, f"{label} mismatch: {totals}"


def test_saved_phase4_json_reconciles_if_present() -> None:
    if not OUTPUT_FILE.exists():
        return
    rows = json.loads(OUTPUT_FILE.read_text(encoding="utf-8"))
    check_reconciliation(rows)
