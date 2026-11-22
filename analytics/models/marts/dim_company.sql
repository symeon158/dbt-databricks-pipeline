WITH job_postings AS (
    SELECT * FROM {{ ref('fct_job_postings') }}
)

SELECT
    company_name,
    COUNT(*) AS total_job_postings,
    -- the filter lives inside the AVG so total_job_postings still counts every job
    CAST(
        AVG(CASE WHEN salary_currency = 'USD' AND salary_period = 'year' THEN salary_avg END)
        AS DECIMAL(18, 2)
    ) AS avg_salary_year
FROM job_postings
GROUP BY company_name
