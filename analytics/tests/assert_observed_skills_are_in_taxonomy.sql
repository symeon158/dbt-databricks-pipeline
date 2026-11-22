-- Every skill in the data should exist in the skill_categories seed. One that does not is
-- dropped from dim_skill and bridge_job_skills, so this warns instead of losing it silently.
{{ config(severity='warn') }}

select
    o.skill_id,
    o.postings_with_skill
from {{ ref('int_skill_observations') }} as o
left anti join {{ ref('skill_categories') }} as t on o.skill_id = t.skill_id
