-- fct_job_postings must hold exactly the jobs in staging: none lost, none invented.
-- Compares distinct job_ids, so it holds whether or not fct is deduplicated.
with staging_jobs as (
    select distinct job_id from {{ ref('stg_job_postings') }}
),

fct_jobs as (
    select distinct job_id from {{ ref('fct_job_postings') }}
)

select
    coalesce(s.job_id, f.job_id) as job_id,
    case when f.job_id is null then 'missing from fct' else 'missing from staging' end as problem
from staging_jobs as s
full outer join fct_jobs as f on s.job_id = f.job_id
where s.job_id is null or f.job_id is null
