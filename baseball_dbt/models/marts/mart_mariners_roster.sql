-- Detailed Mariners 2026 roster projection

{{ config(materialized='table') }}

WITH mariners_batters AS (
    SELECT
        player_name,
        war,
        pa,
        hr,
        avg,
        obp,
        slg,
        wrc_plus,
        RANK() OVER (ORDER BY war DESC) AS war_rank,
        CASE
            WHEN war >= 5 THEN 'Star'
            WHEN war >= 3 THEN 'Above Average'
            WHEN war >= 1.5 THEN 'Average'
            WHEN war >= 0.5 THEN 'Below Average'
            ELSE 'Replacement'
        END AS player_tier
    FROM {{ ref('stg_projections') }}
    WHERE system_id = '{{ var("projection_system", "steamer_2026") }}'
      AND projection_season = {{ var("target_season", 2026) }}
      AND team = 'SEA'
      AND player_type = 'BAT'
),

mariners_pitchers AS (
    SELECT
        player_name,
        war,
        g,
        gs,
        ip,
        era,
        fip,
        RANK() OVER (ORDER BY war DESC) AS war_rank,
        CASE
            WHEN war >= 5 THEN 'Ace'
            WHEN war >= 3 THEN 'Above Average'
            WHEN war >= 1.5 THEN 'Average'
            WHEN war >= 0.5 THEN 'Below Average'
            ELSE 'Replacement'
        END AS player_tier,
        CASE
            WHEN gs >= 15 THEN 'Starter'
            ELSE 'Reliever'
        END AS role
    FROM {{ ref('stg_projections') }}
    WHERE system_id = '{{ var("projection_system", "steamer_2026") }}'
      AND projection_season = {{ var("target_season", 2026) }}
      AND team = 'SEA'
      AND player_type = 'PIT'
)

SELECT
    'BAT' AS player_type,
    player_name,
    ROUND(war, 2) AS war,
    pa AS stat1,
    hr AS stat2,
    ROUND(avg, 3) AS stat3,
    wrc_plus AS stat4,
    NULL AS stat5,
    war_rank,
    player_tier
FROM mariners_batters

UNION ALL

SELECT
    'PIT' AS player_type,
    player_name,
    ROUND(war, 2) AS war,
    CAST(ROUND(ip, 1) AS INTEGER) AS stat1,
    CAST(g AS INTEGER) AS stat2,
    ROUND(era, 2) AS stat3,
    CAST(ROUND(fip, 2) AS INTEGER) AS stat4,
    role AS stat5,
    war_rank,
    player_tier
FROM mariners_pitchers

ORDER BY player_type, war DESC
