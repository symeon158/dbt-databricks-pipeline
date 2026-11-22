-- All or nothing: a posting with salary text has every salary column filled,
-- and a posting without salary text has none.
-- Catches new salary formats that parse_salary() does not understand.
with parsed as (
    select
        job_id,
        job_salary,
        nullif(trim(job_salary), '') is not null as has_salary_text,
        int(salary_min is not null)
            + int(salary_max is not null)
            + int(salary_avg is not null)
            + int(salary_period is not null)
            + int(salary_currency is not null) as filled_columns
    from {{ ref('stg_job_postings') }}
)

select *
from parsed
where (has_salary_text and filled_columns <> 5)
    or (not has_salary_text and filled_columns <> 0)
