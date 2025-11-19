-- Analyze historical prospect outcomes: Did FV 50 prospects from 2017-2020 pan out?
{{ config(materialized='table') }}

WITH historical_prospects AS (
    -- Get prospects ranked 2017-2020 (5-8 years ago, should be in MLB now)
    SELECT
        player_name,
        team_code,
        position,
        ranking_year,
        fv,
        mlb_rank,
        prospect_tier,
        -- Categorize FV
        CASE
            WHEN fv >= 60 THEN '60+ Elite'
            WHEN fv >= 55 THEN '55-60 High'
            WHEN fv >= 50 THEN '50-55 Solid'
            WHEN fv >= 45 THEN '45-50 Moderate'
            ELSE '40-45 Fringe'
        END as fv_tier
    FROM {{ ref('stg_prospects_unified') }}
    WHERE ranking_year BETWEEN 2017 AND 2020
      AND source = 'fangraphs'  -- Use FanGraphs for FV grades
      AND fv IS NOT NULL
),

-- Get actual MLB performance (batting + pitching)
historical_batting AS (
    SELECT
        player_name,
        season,
        war,
        'BAT' as player_type
    FROM raw_historical_batting
    WHERE season BETWEEN 2020 AND 2025  -- Recent performance
),

historical_pitching AS (
    SELECT
        player_name,
        season,
        war,
        'PIT' as player_type
    FROM raw_historical_pitching
    WHERE season BETWEEN 2020 AND 2025
),

-- Combine and get peak/recent performance
current_performance AS (
    SELECT
        player_name,
        MAX(war) as peak_war,
        AVG(war) as avg_war,
        COUNT(*) as seasons_played,
        -- Categorize based on peak performance
        CASE
            WHEN MAX(war) >= 5 THEN 'Star (5+ WAR)'
            WHEN MAX(war) >= 3 THEN 'Solid Starter (3-5 WAR)'
            WHEN MAX(war) >= 2 THEN 'Starter (2-3 WAR)'
            WHEN MAX(war) >= 1 THEN 'Role Player (1-2 WAR)'
            WHEN MAX(war) >= 0 THEN 'Replacement (0-1 WAR)'
            ELSE 'Below Replacement'
        END as mlb_tier
    FROM (
        SELECT * FROM historical_batting
        UNION ALL
        SELECT * FROM historical_pitching
    )
    GROUP BY player_name
),

outcomes AS (
    SELECT
        p.player_name,
        p.ranking_year,
        p.fv,
        p.fv_tier,
        p.mlb_rank,
        p.position,
        COALESCE(m.peak_war, 0) as peak_war,
        COALESCE(m.avg_war, 0) as avg_war,
        COALESCE(m.seasons_played, 0) as seasons_played,
        m.mlb_tier,
        -- Did they make it?
        CASE
            WHEN m.peak_war >= 2 THEN 1  -- MLB regular (had at least one 2+ WAR season)
            WHEN m.peak_war >= 0 THEN 0  -- Made it but replacement level
            ELSE 0                        -- Didn't make it
        END as is_mlb_regular,
        CASE
            WHEN m.peak_war >= 3 THEN 1
            ELSE 0
        END as is_impact_player
    FROM historical_prospects p
    LEFT JOIN current_performance m
        ON p.player_name = m.player_name
)

SELECT
    fv_tier,
    COUNT(*) as total_prospects,
    -- Hit rates
    SUM(is_mlb_regular) as became_mlb_regular,
    SUM(is_impact_player) as became_impact_player,
    ROUND(100.0 * SUM(is_mlb_regular) / COUNT(*), 1) as pct_mlb_regular,
    ROUND(100.0 * SUM(is_impact_player) / COUNT(*), 1) as pct_impact,
    -- Average peak WAR achieved
    ROUND(AVG(peak_war), 2) as avg_peak_war,
    -- Average career WAR per season
    ROUND(AVG(avg_war), 2) as avg_career_war,
    -- Expected value (avg peak WAR * $8M)
    ROUND(AVG(peak_war) * 8000000, 0) as expected_value,
    -- Sample impact players
    GROUP_CONCAT(
        CASE WHEN is_impact_player = 1
        THEN player_name || ' (' || ROUND(peak_war, 1) || ' peak)'
        END,
        ', '
    ) as impact_examples
FROM outcomes
GROUP BY fv_tier
ORDER BY
    CASE fv_tier
        WHEN '60+ Elite' THEN 1
        WHEN '55-60 High' THEN 2
        WHEN '50-55 Solid' THEN 3
        WHEN '45-50 Moderate' THEN 4
        ELSE 5
    END
