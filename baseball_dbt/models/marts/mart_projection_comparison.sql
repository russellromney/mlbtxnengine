-- Compare Steamer vs ZiPS projections for 2026 season

{{ config(materialized='table') }}

WITH steamer_2026 AS (
    SELECT
        player_id,
        player_name,
        team,
        player_type,
        war AS steamer_war
    FROM {{ ref('stg_projections') }}
    WHERE system_id LIKE 'steamer%'
      AND projection_season = 2026
),

zips_2025 AS (
    -- ZiPS 2026 not available yet, using 2025 as proxy
    SELECT
        player_id,
        player_name,
        team,
        player_type,
        war AS zips_war
    FROM {{ ref('stg_projections') }}
    WHERE system_id = 'zips_2025'
      AND projection_season = 2025
)

SELECT
    COALESCE(s.player_id, z.player_id) AS player_id,
    COALESCE(s.player_name, z.player_name) AS player_name,
    COALESCE(s.team, z.team) AS team,
    COALESCE(s.player_type, z.player_type) AS player_type,
    ROUND(s.steamer_war, 2) AS steamer_war,
    ROUND(z.zips_war, 2) AS zips_war,
    ROUND((COALESCE(s.steamer_war, 0) + COALESCE(z.zips_war, 0)) / 2, 2) AS consensus_war,
    ROUND(ABS(COALESCE(s.steamer_war, 0) - COALESCE(z.zips_war, 0)), 2) AS projection_spread,
    CASE
        WHEN s.steamer_war IS NULL THEN 'ZiPS only'
        WHEN z.zips_war IS NULL THEN 'Steamer only'
        WHEN ABS(s.steamer_war - z.zips_war) > 2 THEN 'High disagreement'
        WHEN ABS(s.steamer_war - z.zips_war) > 1 THEN 'Moderate disagreement'
        ELSE 'Agreement'
    END AS agreement_level
FROM steamer_2026 s
FULL OUTER JOIN zips_2025 z
    ON s.player_id = z.player_id
WHERE COALESCE(s.steamer_war, z.zips_war) > 0
ORDER BY consensus_war DESC
