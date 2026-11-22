WITH job_skills AS (
    SELECT * FROM {{ ref('stg_job_skills') }}
)

SELECT DISTINCT
    job_skills.job_id,
    job_skills.skill_id,
    job_skills.skill_keyword
FROM job_skills
-- semi joins guarantee both keys resolve; they filter without multiplying rows
LEFT SEMI JOIN {{ ref('fct_job_postings') }} AS fct
    ON job_skills.job_id = fct.job_id
LEFT SEMI JOIN {{ ref('dim_skill') }} AS dim
    ON job_skills.skill_id = dim.skill_id
