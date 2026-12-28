"""BigQuery client helpers for the GA4 funnel project.

Enforces free-tier safety rules on every query:
- maximum_bytes_billed defaults to 1 GB (1_000_000_000 bytes).
- Never prints secrets or credential contents.
"""

from __future__ import annotations

import os
from pathlib import Path

from dotenv import load_dotenv
from google.cloud import bigquery

PROJECT_ROOT = Path(__file__).resolve().parent.parent
MAX_BYTES_BILLED = 1_000_000_000  # 1 GB safety cap


def load_config() -> dict[str, str]:
    """Load environment variables from .env without printing secrets."""
    load_dotenv(PROJECT_ROOT / ".env")
    project_id = os.getenv("BQ_PROJECT_ID", "").strip()
    dataset = os.getenv("BQ_DATASET", "ga4_funnel").strip() or "ga4_funnel"
    if not project_id or project_id == "your-sandbox-project-id":
        raise ValueError(
            "BQ_PROJECT_ID is missing or still set to the placeholder in .env."
        )
    return {
        "project_id": project_id,
        "dataset": dataset,
    }


def make_client(project_id: str | None = None) -> bigquery.Client:
    """Create a BigQuery client using configured credentials."""
    if project_id is None:
        project_id = load_config()["project_id"]
    return bigquery.Client(project=project_id, location="US")


def make_query_job_config(
    *,
    dry_run: bool = False,
    maximum_bytes_billed: int = MAX_BYTES_BILLED,
) -> bigquery.QueryJobConfig:
    """Build a QueryJobConfig with the 1 GB maximum_bytes_billed cap."""
    if maximum_bytes_billed <= 0 or maximum_bytes_billed > MAX_BYTES_BILLED:
        raise ValueError(
            f"maximum_bytes_billed must be between 1 and {MAX_BYTES_BILLED} bytes."
        )
    return bigquery.QueryJobConfig(
        dry_run=dry_run,
        use_query_cache=not dry_run,
        maximum_bytes_billed=maximum_bytes_billed,
    )


def run_sql_file(
    sql_path: str | Path,
    *,
    dry_run: bool = False,
    client: bigquery.Client | None = None,
) -> tuple[list[dict], int]:
    """Read a .sql file and run it (or dry-run it) against BigQuery.

    Returns (rows_as_dicts, bytes_processed).
    """
    path = Path(sql_path)
    if not path.is_absolute():
        path = PROJECT_ROOT / path
    sql = path.read_text(encoding="utf-8")

    bq_client = client or make_client()
    job_config = make_query_job_config(dry_run=dry_run)
    job = bq_client.query(sql, job_config=job_config)

    if dry_run:
        return [], int(job.total_bytes_processed or 0)

    results = [dict(row.items()) for row in job.result()]
    return results, int(job.total_bytes_processed or 0)
