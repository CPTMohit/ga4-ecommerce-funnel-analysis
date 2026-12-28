"""Run Phase 4 segmentation SQL, save JSON to outputs/, and verify Phase 3 reconciliation."""

from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bq_utils import PROJECT_ROOT, run_sql_file

PHASE3_TOTALS = (61252, 12538, 5034, 2856)
STEP_KEYS = (
    "view_item_users",
    "add_to_cart_users",
    "begin_checkout_users",
    "purchase_users",
)
SEGMENTS = ("device", "country", "entry_month", "first_user_traffic_source")


def pct(num: int, den: int) -> float:
    return round(100.0 * num / den, 2) if den else 0.0


def print_row(label: str, v: int, c: int, ch: int, p: int) -> None:
    print(
        f"{label:38s} | view={v:6d} | cart={c:5d} ({pct(c, v):5.2f}%) "
        f"| chk={ch:5d} ({pct(ch, c):5.2f}%) | pur={p:4d} ({pct(p, ch):5.2f}%) "
        f"| overall={pct(p, v):5.2f}%"
    )


def main() -> int:
    rows, bytes_processed = run_sql_file("sql/04_segments.sql")
    out_path = PROJECT_ROOT / "outputs" / "phase4_segments.json"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(rows, indent=2), encoding="utf-8")

    mb = bytes_processed / (1024 * 1024)
    print(f"QUERY OK: sql/04_segments.sql | {bytes_processed:,} bytes ({mb:.2f} MB) | {len(rows)} rows")

    print("\n--- RECONCILIATION VS PHASE 3 (61252, 12538, 5034, 2856) ---")
    all_ok = True
    for seg in SEGMENTS:
        sub = [r for r in rows if r["segment_type"] == seg]
        totals = tuple(sum(r[k] for r in sub) for k in STEP_KEYS)
        ok = totals == PHASE3_TOTALS
        all_ok = all_ok and ok
        print(f"{seg:26s} | distinct={len(sub):3d} | totals={totals} | match={ok}")

    for seg in ("device", "entry_month", "first_user_traffic_source"):
        print(f"\n--- {seg.upper()} ---")
        for r in (r for r in rows if r["segment_type"] == seg):
            print_row(
                r["segment_value"],
                r["view_item_users"],
                r["add_to_cart_users"],
                r["begin_checkout_users"],
                r["purchase_users"],
            )

    print("\n--- COUNTRY (TOP 15 + OTHER) ---")
    countries = [r for r in rows if r["segment_type"] == "country"]
    for r in countries[:15]:
        print_row(
            r["segment_value"],
            r["view_item_users"],
            r["add_to_cart_users"],
            r["begin_checkout_users"],
            r["purchase_users"],
        )
    other = countries[15:]
    ov, oc, och, op = (sum(r[k] for r in other) for k in STEP_KEYS)
    print_row(f"Other ({len(other)} countries)", ov, oc, och, op)

    if not all_ok:
        raise RuntimeError("Reconciliation FAILED against Phase 3 totals!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
