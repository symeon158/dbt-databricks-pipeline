-- the seed drives the grain: a seeded skill nobody asks for stays, with a count of 0
WITH taxonomy AS (
    SELECT * FROM {{ ref('skill_categories') }}
),

observations AS (
    SELECT * FROM {{ ref('int_skill_observations') }}
)

SELECT
    taxonomy.skill_id,
    taxonomy.display_name,
    taxonomy.category,
    taxonomy.subcategory,
    COALESCE(observations.postings_with_skill, 0) AS postings_with_skill
FROM taxonomy
LEFT JOIN observations
    ON taxonomy.skill_id = observations.skill_id
