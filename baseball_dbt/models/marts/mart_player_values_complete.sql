-- Complete player valuations: projected players + prospects without projections
{{ config(materialized='table') }}

WITH players_with_projections AS (
    -- Players who have Steamer projections
    SELECT
        player_id,
        player_name,
        team,
        position,
        war,
        flexibility_type,
        position_flex_bonus,
        prospect_fv,
        prospect_upside_bonus,
        adjusted_surplus_value as player_value,
        'Projection-Based' as valuation_method,
        adjusted_trade_value_tier as value_tier
    FROM {{ ref('mart_trade_values_enhanced_v2') }}
),

-- Expected values from FanGraphs baseline adjusted for 2025 market
prospect_expected_values AS (
    SELECT
        fv_tier,
        player_type,
        expected_value
    FROM {{ ref('analysis_fangraphs_adjusted_values') }}
),

prospects_without_projections AS (
    -- Prospects with FV grades but no Steamer projections
    SELECT DISTINCT
        p.player_id,
        p.player_name,
        p.team_code as team,
        p.position,
        NULL as war,
        'Single Position' as flexibility_type,
        0 as position_flex_bonus,
        p.fv as prospect_fv,
        -- Determine player type (BAT or PIT)
        CASE
            WHEN p.position IN ('P', 'SP', 'RP', 'LHP', 'RHP') THEN 'PIT'
            ELSE 'BAT'
        END as player_type,
        -- Use expected value based on FV tier AND player type
        COALESCE(ev.expected_value, 0) as prospect_upside_bonus,
        COALESCE(ev.expected_value, 0) as player_value,
        'FV-Based (No Projection)' as valuation_method,
        CASE
            WHEN COALESCE(ev.expected_value, 0) > 15000000 THEN 'High Value'
            WHEN COALESCE(ev.expected_value, 0) > 8000000 THEN 'Positive Value'
            WHEN COALESCE(ev.expected_value, 0) > 3000000 THEN 'Slight Positive'
            ELSE 'Organizational Depth'
        END as value_tier
    FROM {{ ref('stg_prospects_fg') }} p
    LEFT JOIN prospect_expected_values ev
        ON CASE
            WHEN p.fv >= 60 THEN '60+ Elite'
            WHEN p.fv >= 55 THEN '55-60 High'
            WHEN p.fv >= 50 THEN '50-55 Solid'
            WHEN p.fv >= 45 THEN '45-50 Moderate'
            ELSE '40-45 Fringe'
        END = ev.fv_tier
        AND CASE
            WHEN p.position IN ('P', 'SP', 'RP', 'LHP', 'RHP') THEN 'PIT'
            ELSE 'BAT'
        END = ev.player_type
    -- Only include if not already in trade values (no projection)
    WHERE NOT EXISTS (
        SELECT 1
        FROM players_with_projections pwp
        WHERE pwp.player_name = p.player_name
          AND pwp.team = p.team_code
    )
    -- Only current year
    AND p.ranking_year = {{ var("target_season", 2026) }} - 1
    AND p.season = 'midseason'  -- Use most recent
    -- Only prospects with meaningful grades
    AND p.fv >= 40
)

-- Combine both sources
SELECT
    player_id,
    player_name,
    team,
    position,
    war,
    flexibility_type,
    position_flex_bonus,
    prospect_fv,
    prospect_upside_bonus,
    player_value,
    valuation_method,
    value_tier
FROM players_with_projections

UNION ALL

SELECT
    player_id,
    player_name,
    team,
    position,
    war,
    flexibility_type,
    position_flex_bonus,
    prospect_fv,
    prospect_upside_bonus,
    player_value,
    valuation_method,
    value_tier
FROM prospects_without_projections

ORDER BY player_value DESC NULLS LAST
