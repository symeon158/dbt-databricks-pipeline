-- search_date must be the date of searched_at, and a scrape cannot be in the future.
-- One day of slack on the future check allows for time zone differences.
select
    job_id,
    searched_at,
    search_date
from {{ ref('stg_job_postings') }}
where cast(searched_at as date) <> cast(search_date as date)
    or cast(search_date as date) > date_add(current_date(), 1)
