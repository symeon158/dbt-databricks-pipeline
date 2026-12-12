select count(*) as total_rows, count(distinct job_id) as unique_jobs, count(distinct skill_id) as unique_skills
from {{ source('jobs', 'raw_job_skills') }}