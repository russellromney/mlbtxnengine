-- Current projections for all players (using configured system and season)

{{ config(materialized='table') }}

SELECT
    player_name,
    team,
    projection_season,
    player_type,
    war,
    CASE
        WHEN player_type = 'BAT' THEN pa
        WHEN player_type = 'PIT' THEN ip
    END AS playing_time,
    system_id
FROM {{ ref('stg_projections') }}
WHERE system_id = '{{ var("projection_system", "steamer_2026") }}'
  AND projection_season = {{ var("target_season", 2026) }}
ORDER BY war DESC
