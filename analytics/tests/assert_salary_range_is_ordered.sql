-- A parsed salary range must not be inverted, and its midpoint must lie inside it.
-- Catches unhandled number suffixes (e.g. "₹350M–₹2B" parsed as 350000000 to 2).
select
    job_id,
    job_salary,
    salary_min,
    salary_avg,
    salary_max
from {{ ref('stg_job_postings') }}
where salary_min > salary_max
    or salary_avg < salary_min
    or salary_avg > salary_max
