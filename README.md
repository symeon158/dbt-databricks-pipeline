# dbt × Databricks: job postings pipeline

An end-to-end analytics engineering project: **843,097 raw job postings** become a tested star
schema with **SCD Type 2 change history**, rebuilt automatically every day on Databricks.

[![dbt docs](https://github.com/symeon158/dbt-databricks-pipeline/actions/workflows/dbt-docs.yml/badge.svg)](https://github.com/symeon158/dbt-databricks-pipeline/actions/workflows/dbt-docs.yml)
&nbsp;**[📘 Live dbt docs & lineage graph](https://symeon158.github.io/dbt-databricks-pipeline/)**

<p align="center">
  <a href="assets/dbt_databricks_reel.mp4">
    <img src="assets/reel_preview.gif" width="360" alt="Preview of the project walkthrough video: architecture, staging SQL, snapshot timeline and the Databricks job run">
  </a>
  <br>
  <sub>▶ <a href="assets/dbt_databricks_reel.mp4">Watch the full 66-second walkthrough</a></sub>
</p>

## Highlights

- **Layered dbt project on Unity Catalog**: staging views → intermediate → marts tables, with
  docs persisted to the catalog
- **Reusable macros**: a regex salary parser (`"£28K–£38K a year"` → `28000 · 38000 · year · GBP`)
  and Jinja-generated boolean feature flags
- **Incremental MERGE fact table** with a watermark and deterministic deduplication
- **SCD2 snapshot** of posting content, backfilled from the full scrape history
- **47 data tests + 10 unit tests** run on every build
- **Fully automated**: a Databricks Asset Bundle job pulls this repo, loads raw data and runs
  `dbt build` daily; GitHub Actions republishes the docs site

## Architecture

```mermaid
flowchart LR
    GH[GitHub repo] -->|git_source| JOB

    subgraph JOB[Databricks job · daily 08:00 UTC]
        direction TB
        LOAD[load_raw<br/>notebook] --> BUILD[dbt build]
    end

    LOAD --> RAW[(raw.jobs<br/>bronze)]
    RAW --> STG[staging<br/>views]
    STG --> INT[intermediate<br/>views]
    INT --> MARTS[marts<br/>tables]
    STG --> MARTS
    STG --> SNAP[snapshots<br/>SCD2]

    GH -->|GitHub Actions| DOCS[dbt docs<br/>GitHub Pages]
```

| Layer | Schema | Materialization | Models |
|---|---|---|---|
| Raw (bronze) | `raw.jobs` | Delta tables from parquet | `raw_job_postings`, `raw_job_skills` |
| Staging | `dev.staging` | view | `stg_job_postings`, `stg_job_skills`, `stg_job_postings_current` (ephemeral) |
| Intermediate | `dev.intermediate` | view | `int_skill_observations` |
| Marts | `dev.marts` | table / incremental | `fct_job_postings`, `dim_company`, `dim_skill`, `bridge_job_skills` |
| Snapshots | `dev.snapshots` | SCD2 snapshot | `job_postings_snapshot` |
| Seeds | `dev.seeds` | seed | `skill_categories` (1,422-skill taxonomy) |

## How it works

### Staging: clean, parse, flag

[`stg_job_postings.sql`](analytics/models/staging/stg_job_postings.sql) drops error rows, trims
and normalizes text, parses salary text with the
[`parse_salary`](analytics/macros/parse_salary.sql) macro into `salary_min`, `salary_max`,
`salary_avg`, `salary_period` and `salary_currency`, and generates one boolean column per benefit
tag with a Jinja loop (`has_health_insurance`, `has_paid_time_off`, …).

Staging keeps **one row per posting per scrape event** (685,695 rows for 491,140 jobs), so
`job_id` is deliberately not unique there. Deduplication happens downstream with a deterministic
tie-break.

### Marts: an incremental star schema

[`fct_job_postings`](analytics/models/marts/fct_job_postings.sql) is an incremental `merge` on
`job_id`. Each run reprocesses rows from the latest loaded `search_date` onwards and keeps each
job's latest scrape. Around it sit `dim_company`, `dim_skill` (driven by the seeded taxonomy, so
unobserved skills still get a row) and `bridge_job_skills`.

### Snapshot: what changed, and when

[`job_postings_snapshot`](analytics/snapshots/snapshots.yml) uses the `check` strategy on posting
content only (title, company, location, schedule, remote flag, salary range and period, benefit
flags). Scrape metadata is excluded, otherwise every re-scrape would look like a change.
`updated_at: searched_at` puts data time, not run time, into `dbt_valid_from` / `dbt_valid_to`.

- **504,568** version rows for **491,140** jobs, **13,428** recorded changes
- History was backfilled once with
  [`backfill_job_postings_snapshot`](analytics/macros/backfill_job_postings_snapshot.sql)
  (`dbt run-operation`); `dbt snapshot` takes over from there
- `salary_currency` is left out of the watched columns: the same posting appears as
  "SGD 60K–120K" or "€60K–120K" depending on the search, which is not a real change

### Testing

- **Generic tests**: `not_null`, `relationships`, `accepted_values` in the model YAML
- **Singular tests** in [`analytics/tests/`](analytics/tests): salary fully parsed and ordered,
  valid search dates, fact IDs match staging, observed skills exist in the taxonomy, and SCD2
  integrity (exactly one current row per job, contiguous versions)
- **Unit tests** for the salary parser, extension flags, the incremental high-water mark,
  latest-scrape selection and the dimension logic

## Automation

### Daily Databricks job

[`databricks.yml`](databricks.yml) is a Databricks Asset Bundle that defines the
`daily_jobs_pipeline` job. It checks out this repo on every run (`git_source`), so a push is
picked up by the next run with no redeploy.

1. **`load_raw`**: [`scripts/load_raw.py`](scripts/load_raw.py) downloads the dataset into a
   Unity Catalog Volume and lands the `raw.jobs` tables
2. **`dbt_build`**: `dbt deps` then `dbt build` (seeds, models, snapshot and all tests in
   dependency order), on a serverless SQL warehouse

Runs daily at 08:00 UTC and emails on failure. After changing `databricks.yml`:

```bash
databricks bundle deploy
databricks bundle run daily_job_postings_snapshot   # optional: run it now
```

### dbt docs on GitHub Pages

[`.github/workflows/dbt-docs.yml`](.github/workflows/dbt-docs.yml) runs
`dbt docs generate --static` against Databricks and publishes the result to
**[symeon158.github.io/dbt-databricks-pipeline](https://symeon158.github.io/dbt-databricks-pipeline/)**.
It runs on every push that touches `analytics/`, daily at 09:30 UTC (after the job, so table stats
are current) and on demand. Credentials come from repository secrets (`DATABRICKS_HOST`,
`DATABRICKS_HTTP_PATH`, `DATABRICKS_TOKEN`) through a CI-only
[profile](.github/dbt/profiles.yml).

## Run it locally

Requires Python 3.10+, [uv](https://docs.astral.sh/uv/) and a Databricks SQL warehouse.

```bash
uv sync                       # installs dbt from pyproject.toml
cd analytics
dbt deps
dbt build                     # everything, in dependency order
dbt snapshot                  # snapshot only
```

dbt reads the `databricks` profile from `~/.dbt/profiles.yml`:

```yaml
databricks:
  target: dev
  outputs:
    dev:
      type: databricks
      catalog: dev
      schema: default
      host: <workspace-host>.cloud.databricks.com
      http_path: /sql/1.0/warehouses/<warehouse-id>
      token: <personal-access-token>
      threads: 4
```

First-time snapshot setup: `dbt run-operation backfill_job_postings_snapshot`, then `dbt snapshot`.

## Project structure

```
├── analytics/                  dbt project
│   ├── models/
│   │   ├── staging/            cleaning, parsing, flags
│   │   ├── intermediate/       re-grain per skill
│   │   └── marts/              fact, dimensions, bridge
│   ├── snapshots/              SCD2 snapshot config
│   ├── macros/                 parse_salary, backfill, schema naming, …
│   ├── seeds/                  skill taxonomy
│   └── tests/                  singular tests
├── scripts/load_raw.py         Databricks notebook: download + land raw tables
├── databricks.yml              Asset Bundle: the daily job
├── .github/workflows/          dbt docs → GitHub Pages
└── assets/                     walkthrough video + preview
```

## Credits

The dataset (job postings scraped July 2025 – June 2026), the `load_raw` notebook and the skill
taxonomy come from Luke Barousse's
[dbt Analytics Engineering course](https://github.com/lukebarousse/dbt_Analytics_Engineering_Course).
The dataset is a fixed release, so the daily job reloads the same data; new snapshot history
appears only when new scrapes are added to the source.
