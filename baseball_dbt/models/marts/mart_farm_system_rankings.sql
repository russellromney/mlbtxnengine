-- Farm system rankings using ALL prospects (not just those without MLB projections)
-- Based on FanGraphs adjusted 2025 values
{{ config(materialized='table') }}

WITH prospect_values AS (
    SELECT
        fv_tier,
        player_type,
        expected_value
    FROM {{ ref('analysis_fangraphs_adjusted_values') }}
),

all_prospects AS (
    SELECT
        p.player_name,
        p.team_code as team,
        p.position,
        p.fv,
        p.org_rank,

        -- Determine player type
        CASE
            WHEN p.position IN ('P', 'SP', 'RP', 'LHP', 'RHP', 'MIRP', 'LOOGY') THEN 'PIT'
            ELSE 'BAT'
        END as player_type,

        -- Map to FV tier
        CASE
            WHEN p.fv >= 60 THEN '60+ Elite'
            WHEN p.fv >= 55 THEN '55-60 High'
            WHEN p.fv >= 50 THEN '50-55 Solid'
            WHEN p.fv >= 45 THEN '45-50 Moderate'
            WHEN p.fv >= 40 THEN '40-45 Fringe'
            ELSE '35-40 Deep'
        END as fv_tier

    FROM {{ ref('stg_prospects_fg') }} p
    WHERE p.ranking_year = {{ var("target_season", 2026) }} - 1
      AND p.season = 'midseason'  -- Use most recent rankings
      AND p.fv >= 35  -- Include FV 35+ (FanGraphs standard)
),

prospects_with_values AS (
    SELECT
        ap.*,
        COALESCE(pv.expected_value, 0) as prospect_value
    FROM all_prospects ap
    LEFT JOIN prospect_values pv
        ON ap.fv_tier = pv.fv_tier
        AND ap.player_type = pv.player_type
),

team_farm_values AS (
    SELECT
        tc.official_code as team,
        tc.team_name,
        tc.division,
        tc.league,

        COUNT(*) as total_prospects,

        -- Prospect counts by tier
        SUM(CASE WHEN fv >= 60 THEN 1 ELSE 0 END) as elite_prospects,
        SUM(CASE WHEN fv >= 55 AND fv < 60 THEN 1 ELSE 0 END) as high_prospects,
        SUM(CASE WHEN fv >= 50 AND fv < 55 THEN 1 ELSE 0 END) as solid_prospects,
        SUM(CASE WHEN fv >= 45 AND fv < 50 THEN 1 ELSE 0 END) as moderate_prospects,
        SUM(CASE WHEN fv >= 40 AND fv < 45 THEN 1 ELSE 0 END) as fringe_prospects,

        -- Total farm value
        SUM(prospect_value) as total_farm_value,

        -- Average prospect value
        ROUND(AVG(prospect_value), 0) as avg_prospect_value,

        -- Top prospect
        MAX(CASE WHEN org_rank = 1 THEN player_name END) as top_prospect,
        MAX(CASE WHEN org_rank = 1 THEN fv END) as top_prospect_fv

    FROM prospects_with_values pwv
    LEFT JOIN {{ ref('stg_team_codes') }} tc
        ON pwv.team = tc.team_code
    GROUP BY tc.official_code, tc.team_name, tc.division, tc.league
)

SELECT
    team,
    team_name,
    division,
    league,

    -- Value metrics
    ROUND(total_farm_value / 1000000.0, 1) as farm_value_millions,
    ROUND(avg_prospect_value / 1000000.0, 1) as avg_value_millions,

    -- Prospect counts
    total_prospects,
    elite_prospects,
    high_prospects,
    solid_prospects,

    -- Farm system grade
    CASE
        WHEN total_farm_value >= 200000000 THEN 'Elite (200M+)'
        WHEN total_farm_value >= 150000000 THEN 'Strong (150-200M)'
        WHEN total_farm_value >= 100000000 THEN 'Above Average (100-150M)'
        WHEN total_farm_value >= 50000000 THEN 'Average (50-100M)'
        ELSE 'Below Average (<50M)'
    END as farm_grade,

    -- Top prospect info
    top_prospect,
    top_prospect_fv

FROM team_farm_values
ORDER BY total_farm_value DESC
