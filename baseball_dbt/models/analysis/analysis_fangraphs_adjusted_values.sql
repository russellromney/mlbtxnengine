-- FanGraphs baseline values adjusted for 2025 market and historical outcomes
{{ config(materialized='table') }}

WITH fangraphs_baseline AS (
    -- FanGraphs 2025 published valuations (from farm system rankings)
    SELECT '70' as fv_grade, 'BAT' as player_type, 172000000 as fg_value
    UNION ALL SELECT '70', 'PIT', 185000000
    UNION ALL SELECT '65', 'BAT', 87000000
    UNION ALL SELECT '65', 'PIT', 84000000
    UNION ALL SELECT '60', 'BAT', 55000000
    UNION ALL SELECT '60', 'PIT', 60000000
    UNION ALL SELECT '55', 'BAT', 46000000
    UNION ALL SELECT '55', 'PIT', 34000000
    UNION ALL SELECT '50', 'BAT', 28000000
    UNION ALL SELECT '50', 'PIT', 21000000
    UNION ALL SELECT '45', 'BAT', 8000000  -- Using 45+ tier
    UNION ALL SELECT '45', 'PIT', 6000000
    UNION ALL SELECT '40', 'BAT', 4000000  -- Using 40+ tier
    UNION ALL SELECT '40', 'PIT', 3000000
    UNION ALL SELECT '35', 'BAT', 500000  -- FV 35+ tier
    UNION ALL SELECT '35', 'PIT', 500000
),

-- Map to our FV tiers
fv_tier_mapping AS (
    SELECT
        CASE
            WHEN fv_grade >= '60' THEN '60+ Elite'
            WHEN fv_grade >= '55' THEN '55-60 High'
            WHEN fv_grade >= '50' THEN '50-55 Solid'
            WHEN fv_grade >= '45' THEN '45-50 Moderate'
            WHEN fv_grade >= '40' THEN '40-45 Fringe'
            ELSE '35-40 Deep'
        END as fv_tier,
        player_type,
        AVG(fg_value) as avg_fg_value
    FROM fangraphs_baseline
    GROUP BY fv_tier, player_type
),

-- Get historical success rates by position
historical_outcomes AS (
    SELECT
        fv_tier,
        CAST(REPLACE(pct_became_regular, '%', '') AS REAL) / 100.0 as success_rate,
        mean_peak_war,
        median_peak_war
    FROM {{ ref('analysis_prospect_outcomes_v2') }}
),

-- 2025 market adjustment: FG values are from 2019, adjust for inflation
-- Average $/WAR has gone from ~$8M (2019) to ~$9M (2025) = 12.5% increase
adjusted_baseline AS (
    SELECT
        fm.fv_tier,
        fm.player_type,
        fm.avg_fg_value as fg_2019_value,

        -- Inflation adjust to 2025 (12.5% increase)
        ROUND(fm.avg_fg_value * 1.125, 0) as fg_2025_value,

        ho.success_rate,
        ho.mean_peak_war,
        ho.median_peak_war

    FROM fv_tier_mapping fm
    LEFT JOIN historical_outcomes ho ON fm.fv_tier = ho.fv_tier
)

SELECT
    fv_tier,
    player_type,

    -- FanGraphs values
    fg_2019_value,
    fg_2025_value as expected_value,

    -- Historical context
    ROUND(success_rate * 100, 1) || '%' as pct_becomes_regular,
    mean_peak_war,

    -- Pitcher discount already baked into FG values
    CASE
        WHEN player_type = 'BAT' THEN 'Position Player'
        ELSE 'Pitcher (injury discount)'
    END as notes

FROM adjusted_baseline
ORDER BY
    player_type DESC,
    CASE fv_tier
        WHEN '60+ Elite' THEN 1
        WHEN '55-60 High' THEN 2
        WHEN '50-55 Solid' THEN 3
        WHEN '45-50 Moderate' THEN 4
        ELSE 5
    END
