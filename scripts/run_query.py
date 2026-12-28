"""CLI runner for standalone SQL files in sql/.

Usage:
    python scripts/run_query.py sql/01_test_connection.sql
    python scripts/run_query.py sql/01_test_connection.sql --dry-run
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bq_utils import MAX_BYTES_BILLED, run_sql_file


def main() -> int:
    parser = argparse.ArgumentParser(description="Run a BigQuery .sql file safely.")
    parser.add_argument("sql_file", help="Path to the .sql file to run.")
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Estimate bytes processed without running the query.",
    )
    args = parser.parse_args()

    rows, bytes_processed = run_sql_file(args.sql_file, dry_run=args.dry_run)
    mb = bytes_processed / (1024 * 1024)
    cap_mb = MAX_BYTES_BILLED / (1024 * 1024)

    if args.dry_run:
        print(f"DRY RUN OK: {args.sql_file}")
        print(f"Estimated bytes processed: {bytes_processed:,} ({mb:.2f} MB / {cap_mb:.2f} MB cap)")
        return 0

    print(f"QUERY OK: {args.sql_file}")
    print(f"Bytes processed: {bytes_processed:,} ({mb:.2f} MB / {cap_mb:.2f} MB cap)")
    print(f"Rows returned: {len(rows)}")
    print(json.dumps(rows, indent=2, default=str))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
