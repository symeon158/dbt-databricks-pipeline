{#- Change these two to count postings by another column, e.g. 'job_schedule_type' / 'schedule_type'. -#}
{%- set group_by_column = 'search_term' -%}
{%- set group_by_alias = 'role' -%}

select
    {{ group_by_column }} as {{ group_by_alias }},
    count(*) as postings
from {{ ref('stg_job_postings') }}
group by {{ group_by_column }}
order by postings desc
