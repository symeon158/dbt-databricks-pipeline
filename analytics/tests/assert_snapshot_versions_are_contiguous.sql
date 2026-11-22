-- Versions of a job must line up: each one ends exactly when the next begins, so there are
-- no gaps, overlaps or backwards windows.
with versions as (
    select
        job_id,
        dbt_valid_from,
        dbt_valid_to,
        lead(dbt_valid_from) over (partition by job_id order by dbt_valid_from) as next_valid_from
    from {{ ref('job_postings_snapshot') }}
)

select *
from versions
where not (dbt_valid_to <=> next_valid_from)
    or dbt_valid_to <= dbt_valid_from
