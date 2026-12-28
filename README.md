# GA4 Marketing Funnel Analysis

## Question
Where do online shoppers drop off before buying on the Google Merchandise Store, and what 3 actions should we take to improve conversion?

## Data Source
- Public dataset: `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
- Runs on the **BigQuery Sandbox** (free tier, no billing enabled).

## Method
*(To be completed in Phases 2–5.)*

## Findings
*(To be completed from verified query outputs in Phases 3–4.)*

## Recommendations
*(3 data-backed recommendations to be added in Phase 7.)*

## Limits
*(To be documented in Phase 7.)*

## Project Structure
```
ga4-funnel/
├── notes/            # Exploration notes and hand-check logs
├── scripts/          # Python scripts to run and verify BigQuery SQL
├── sql/              # Standalone .sql files (source of truth for all queries)
├── tests/            # pytest unit and data-quality checks
├── .env.example      # Template for local environment variables (no secrets)
├── .gitignore        # Excludes .env, key files, venv, and cache files
├── requirements.txt  # Pinned Python dependencies
└── README.md         # Project write-up
```

## Setup
1. Create and activate a virtual environment:
   ```powershell
   python -m venv .venv
   .\.venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```
2. Copy `.env.example` to `.env` and fill in your BigQuery Sandbox project ID (and credentials path if using a service account key).
3. Run the connection test:
   ```powershell
   python scripts/run_query.py sql/01_test_connection.sql
   ```
4. Run unit tests:
   ```powershell
   pytest
   ```

## Free-Tier & Safety Rules
- **BigQuery Sandbox only**: no billing, no DML, no streaming inserts.
- **Query cap**: `maximum_bytes_billed` is enforced at 1 GB (`1_000_000_000` bytes) on every query.
- **Rebuildable tables**: sandbox tables expire after 60 days, so every summary table can be recreated from `sql/`.
