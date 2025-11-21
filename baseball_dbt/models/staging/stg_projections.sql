-- Unified view of all projection data (batting + pitching)

{{ config(materialized='view') }}

WITH batting AS (
    SELECT
        system_id,
        player_name,
        team,
        projection_season,
        'BAT' AS player_type,
        war,
        g,
        pa,
        hr,
        avg,
        obp,
        slg,
        wrc_plus,
        off,
        def,
        player_id,
        mlbam_id,
        -- Null pitching columns
        NULL AS gs,
        NULL AS ip,
        NULL AS era,
        NULL AS fip,
        NULL AS k_per_9,
        NULL AS bb_per_9
    FROM raw_batting_projections
),

pitching AS (
    SELECT
        system_id,
        player_name,
        team,
        projection_season,
        'PIT' AS player_type,
        war,
        g,
        NULL AS pa,
        NULL AS hr,
        NULL AS avg,
        NULL AS obp,
        NULL AS slg,
        NULL AS wrc_plus,
        NULL AS off,
        NULL AS def,
        player_id,
        mlbam_id,
        -- Pitching-specific columns
        gs,
        ip,
        era,
        fip,
        k_per_9,
        bb_per_9
    FROM raw_pitching_projections
)

SELECT * FROM batting
UNION ALL
SELECT * FROM pitching
