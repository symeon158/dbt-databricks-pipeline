{#
    One-time backfill: builds job_postings_snapshot from the full scrape log in staging, as if
    `dbt snapshot` had run every day. Afterwards `dbt snapshot` takes over. Adapted from the
    course's scripts/backfill_job_postings_snapshot.sql.

        dbt run-operation backfill_job_postings_snapshot

    It creates the table only when it does not exist yet, so it can never overwrite history.
    Keep watched_cols equal to check_cols in snapshots/snapshots.yml, and the ORDER BY equal to
    stg_job_postings_current; otherwise the next `dbt snapshot` records false versions.
#}
{% macro backfill_job_postings_snapshot() %}
    {%- set watched_cols = [
        'job_title', 'company_name', 'job_location', 'job_schedule_type', 'job_work_from_home',
        'salary_min', 'salary_max', 'salary_period', 'salary_currency',
        'has_health_insurance', 'has_dental_insurance', 'has_paid_time_off', 'has_no_degree_mentioned',
    ] -%}
    {%- set staging = target.database ~ '.staging.stg_job_postings' -%}
    {%- set snapshot_schema = target.database ~ '.snapshots' -%}

    {% do run_query('CREATE SCHEMA IF NOT EXISTS ' ~ snapshot_schema) %}

    {% set backfill_sql %}
        CREATE TABLE {{ snapshot_schema }}.job_postings_snapshot AS
        WITH daily AS (
            -- one row per job per scrape day
            SELECT
                *,
                -- to_json keeps column names, so nulls cannot make two different rows look alike
                MD5(TO_JSON(STRUCT({{ watched_cols | join(', ') }}))) AS _sig
            FROM {{ staging }}
            QUALIFY ROW_NUMBER() OVER (
                PARTITION BY job_id, search_date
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
        ),

        compared AS (
            SELECT
                *,
                LAG(_sig) OVER (PARTITION BY job_id ORDER BY searched_at) AS _prev_sig
            FROM daily
        ),

        versions AS (
            SELECT * EXCEPT (_sig, _prev_sig)
            FROM compared
            WHERE _prev_sig IS NULL OR _sig <> _prev_sig
        )

        SELECT
            *,
            MD5(CONCAT(job_id, '|', CAST(searched_at AS STRING))) AS dbt_scd_id,
            searched_at AS dbt_updated_at,
            searched_at AS dbt_valid_from,
            LEAD(searched_at) OVER (PARTITION BY job_id ORDER BY searched_at) AS dbt_valid_to
        FROM versions
    {% endset %}

    {% do run_query(backfill_sql) %}
    {% do log('Created ' ~ snapshot_schema ~ '.job_postings_snapshot', info=true) %}
{% endmacro %}
