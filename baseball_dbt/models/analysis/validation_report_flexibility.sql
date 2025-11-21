-- Comprehensive validation report for positional flexibility system
-- Shows detailed breakdown for top multi-position players
{{ config(materialized='view') }}

WITH player_war AS (
    SELECT
        player_id,
        player_name,
        war as projected_war
    FROM {{ ref('stg_projections') }}
    WHERE player_type = 'BAT'  -- Only batters
),

defensive_comp AS (
    SELECT
        player_id,
        player_name,
        position,
        recent_games,
        composite_defensive_score,
        defensive_percentile,
        defensive_tier,
        defensive_multiplier
    FROM {{ ref('core_defensive_competency') }}
),

flexibility AS (
    SELECT
        player_id,
        player_name,
        primary_position,
        total_positions,
        positions_played,
        flexibility_type,
        flexibility_premium_pct,
        context_multiplier,
        adjusted_flexibility_premium
    FROM {{ ref('core_positional_flexibility_v4') }}
),

flex_dollars AS (
    SELECT
        player_id,
        player_name,
        flexibility_war_bonus,
        position_flex_bonus_dollars,
        bonus_pct_of_war
    FROM {{ ref('core_positional_flexibility_dollars') }}
),

final_values AS (
    SELECT
        player_id,
        player_name,
        position,
        war,
        position_flex_bonus,
        player_value
    FROM {{ ref('mart_player_values_complete') }}
    WHERE flexibility_type IN ('Two-Position', 'Multi-Position')
)

SELECT
    fv.player_name,
    f.primary_position,
    f.total_positions,
    f.positions_played,
    f.flexibility_type,

    -- WAR metrics
    ROUND(pw.projected_war, 2) as projected_war,
    ROUND(fd.flexibility_war_bonus, 3) as war_bonus,
    ROUND(pw.projected_war + fd.flexibility_war_bonus, 2) as total_war,

    -- Flexibility calculations
    ROUND(f.flexibility_premium_pct, 1) as flex_premium_pct,
    ROUND(f.context_multiplier, 2) as context_mult,
    ROUND(f.adjusted_flexibility_premium * 100, 1) as adj_premium_pct,

    -- Dollar values
    ROUND(fd.position_flex_bonus_dollars / 1000000.0, 2) as flex_bonus_millions,
    ROUND(fv.player_value / 1000000.0, 1) as total_value_millions,
    ROUND(fd.bonus_pct_of_war, 1) as bonus_pct_of_war,

    -- Defensive breakdowns (top 2 positions)
    (SELECT GROUP_CONCAT(
        position || ': ' ||
        CAST(ROUND(recent_games, 0) AS TEXT) || 'g (' ||
        defensive_tier || ', ' ||
        CAST(ROUND(composite_defensive_score, 1) AS TEXT) || ')',
        ' | '
    )
    FROM (
        SELECT *
        FROM defensive_comp dc
        WHERE dc.player_id = fv.player_id
        ORDER BY recent_games DESC
        LIMIT 2
    )) as defensive_breakdown

FROM final_values fv
LEFT JOIN player_war pw ON fv.player_id = pw.player_id
LEFT JOIN flexibility f ON fv.player_id = f.player_id
LEFT JOIN flex_dollars fd ON fv.player_id = fd.player_id

WHERE fd.position_flex_bonus_dollars > 0

ORDER BY fd.position_flex_bonus_dollars DESC
LIMIT 50
