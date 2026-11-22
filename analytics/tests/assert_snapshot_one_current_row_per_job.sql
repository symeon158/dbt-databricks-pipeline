-- Every job in staging has exactly one current version in the snapshot.
with current_rows as (
    select job_id, count(*) as n
    from {{ ref('job_postings_snapshot') }}
    where dbt_valid_to is null
    group by job_id
),

staging_jobs as (
    select distinct job_id from {{ ref('stg_job_postings') }}
)

select
    s.job_id,
    coalesce(c.n, 0) as current_rows
from staging_jobs as s
left join current_rows as c on s.job_id = c.job_id
where coalesce(c.n, 0) <> 1
