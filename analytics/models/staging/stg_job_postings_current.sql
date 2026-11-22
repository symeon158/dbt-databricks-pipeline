-- snapshot input, not served: each job's current row as of a cutoff day. ephemeral, so it is
-- inlined into job_postings_snapshot and never lands in the warehouse.
-- as_of replays an earlier day, e.g. --vars '{as_of: 2025-09-01}'. only ever move it forward:
-- snapshotting an older day after a newer one would record the old values as a new version.
{{ config(materialized='ephemeral') }}

SELECT *
FROM {{ ref('stg_job_postings') }}
WHERE search_date <= CAST('{{ var("as_of", run_started_at.strftime("%Y-%m-%d")) }}' AS DATE)
-- same pick as fct_job_postings: latest scrape, with columns after searched_at breaking ties
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY job_id
    ORDER BY
        searched_at DESC,
        search_term,
        search_location,
        job_title,
        company_name,
        job_location,
        source_platform,
        job_salary,
        job_extensions_raw
) = 1
