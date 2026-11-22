{{
    config(
        materialized='incremental',
        incremental_strategy='merge',
        unique_key='job_id',
        on_schema_change='fail'
    )
}}

WITH job_postings AS (
    SELECT * FROM {{ ref('stg_job_postings') }}
    {% if is_incremental() %}
    -- >= rather than >: more scrapes can land on the latest loaded date. Reprocessing
    -- that whole date is safe because the merge updates on job_id.
    WHERE search_date >= (
        SELECT COALESCE(MAX(search_date), DATE '1900-01-01') FROM {{ this }}
    )
    {% endif %}
),

latest_scrape AS (
    SELECT *
    FROM job_postings
    -- columns after search_at only break ties, so reruns always pick the same row
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY job_id
        ORDER BY
            search_at DESC,
            search_term,
            search_location,
            job_title,
            company_name,
            job_location,
            job_via,
            job_salary,
            job_extensions_raw
    ) = 1
)

SELECT
    job_id,
    job_title,
    search_term,
    company_name,
    job_location,
    job_via AS source_platform,
    job_schedule_type,
    job_work_from_home,
    search_date,
    salary_min,
    salary_max,
    avg_salary AS salary_avg,
    salary_period,
    salary_currency,
    has_health_insurance,
    has_dental_insurance,
    has_paid_time_off,
    has_no_degree_mentioned
FROM latest_scrape
