"""Rebuild Phase 5 summary tables in BigQuery Sandbox (no DML) and verify totals.

Because BigQuery Sandbox tables expire after 60 days, running this script
recreates all dashboard tables from the standalone .sql files in sql/.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

from google.cloud import bigquery

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bq_utils import PROJECT_ROOT, load_config, make_client, make_query_job_config

PHASE3_TOTALS = (61252, 12538, 5034, 2856)
BUILD_FILES = (
    "sql/05_create_funnel_overall.sql",
    "sql/05_create_funnel_daily_segments.sql",
    "sql/05_create_funnel_daily_trend.sql",
)
VERIFY_FILE = "sql/05_verify_tables.sql"


def render_sql(rel_path: str, project_id: str, dataset: str) -> str:
    raw = (PROJECT_ROOT / rel_path).read_text(encoding="utf-8")
    return raw.replace("{PROJECT_ID}", project_id).replace("{DATASET}", dataset)


def ensure_dataset(client: bigquery.Client, project_id: str, dataset: str) -> None:
    dataset_ref = bigquery.Dataset(f"{project_id}.{dataset}")
    dataset_ref.location = "US"
    client.create_dataset(dataset_ref, exists_ok=True)
    print(f"DATASET READY: {project_id}.{dataset} (location=US)")


def main() -> int:
    cfg = load_config()
    project_id = cfg["project_id"]
    dataset = cfg["dataset"]
    client = make_client(project_id)

    ensure_dataset(client, project_id, dataset)

    for rel_path in BUILD_FILES:
        sql = render_sql(rel_path, project_id, dataset)
        dry_job = client.query(sql, job_config=make_query_job_config(dry_run=True))
        est_bytes = int(dry_job.total_bytes_processed or 0)
        print(f"DRY RUN OK: {rel_path} ({est_bytes:,} bytes / {est_bytes/1024/1024:.2f} MB)")

        job = client.query(sql, job_config=make_query_job_config(dry_run=False))
        job.result()
        act_bytes = int(job.total_bytes_processed or 0)
        print(f"BUILT OK:   {rel_path} ({act_bytes:,} bytes / {act_bytes/1024/1024:.2f} MB)")

    verify_sql = render_sql(VERIFY_FILE, project_id, dataset)
    rows = [dict(r.items()) for r in client.query(verify_sql, job_config=make_query_job_config()).result()]
    print("\n--- TABLE RECONCILIATION VS PHASE 3 (61252, 12538, 5034, 2856) ---")
    all_ok = True
    for r in rows:
        totals = (
            r["view_item_users"],
            r["add_to_cart_users"],
            r["begin_checkout_users"],
            r["purchase_users"],
        )
        ok = totals == PHASE3_TOTALS
        all_ok = all_ok and ok
        print(f"{r['table_name']:24s} | rows={r['row_count']:5d} | totals={totals} | match={ok}")

    # Fetch daily trend to inspect the Nov -> Dec jump (tiny 92-row table)
    trend_sql = f"SELECT * FROM `{project_id}.{dataset}.funnel_daily_trend` ORDER BY entry_date"
    trend_rows = [dict(r.items()) for r in client.query(trend_sql, job_config=make_query_job_config()).result()]
    out_path = PROJECT_ROOT / "outputs" / "phase5_daily_trend.json"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(json.dumps(trend_rows, indent=2, default=str), encoding="utf-8")

    print("\n--- DAILY TREND AROUND NOV->DEC AND DEC->JAN ---")
    for r in trend_rows:
        d = str(r["entry_date"])
        if d.startswith("2020-11-2") or d.startswith("2020-11-3") or d.startswith("2020-12-0") or d.startswith("2020-12-3") or d.startswith("2021-01-0"):
            print(
                f"{d} | view={r['view_item_users']:4d} | cart={r['add_to_cart_users']:3d} "
                f"({r['view_to_cart_pct']:5.2f}%) | chk={r['begin_checkout_users']:3d} "
                f"| pur={r['purchase_users']:3d} | overall={r['view_to_purchase_pct']:5.2f}%"
            )

    if not all_ok:
        raise RuntimeError("Summary table totals do not match Phase 3!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
