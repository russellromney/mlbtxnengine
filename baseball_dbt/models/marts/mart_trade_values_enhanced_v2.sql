-- Enhanced trade values with position flexibility and prospect upside
{{ config(materialized='table') }}

WITH base_trade_value AS (
    SELECT * FROM {{ ref('mart_trade_values') }}
),

-- Get position flexibility bonuses
position_flex AS (
    SELECT
        player_id,
        player_name,
        primary_position,
        total_positions,
        positions_played,
        flexibility_type,
        position_flex_bonus_dollars
    FROM {{ ref('core_positional_flexibility_dollars') }}
),

-- Get prospect upside
prospect_upside AS (
    SELECT
        player_id,
        player_name,
        best_rank,
        best_fv,
        best_prospect_tier,
        prospect_upside_score,
        prospect_upside_value,
        upside_tier
    FROM {{ ref('core_prospect_history') }}
)

SELECT
    tv.player_id,
    tv.player_name,
    tv.team,
    tv.player_type,
    tv.war,
    tv.salary_2026,
    tv.aav,
    tv.years_remaining,
    tv.end_season,
    tv.contract_type,
    tv.surplus_value,
    tv.cost_per_war,
    tv.trade_value_tier,
    tv.tradability,
    -- Position from flexibility or player_type
    COALESCE(pf.primary_position, SUBSTR(tv.player_type, 1, INSTR(tv.player_type, ' ') - 1)) as position,
    COALESCE(pf.total_positions, 1) as positions_played,
    COALESCE(pf.flexibility_type, 'Single Position') as flexibility_type,
    -- Prospect upside data
    pu.best_rank as prospect_best_rank,
    pu.best_fv as prospect_fv,
    pu.best_prospect_tier,
    COALESCE(pu.upside_tier, 'Minimal Upside') as upside_tier,
    COALESCE(pu.prospect_upside_score, 0) as prospect_upside_score,
    -- Bonuses (in dollars)
    COALESCE(pf.position_flex_bonus_dollars, 0) as position_flex_bonus,
    COALESCE(pu.prospect_upside_value, 0) as prospect_upside_bonus,
    -- Adjusted surplus value (includes position flexibility + prospect upside)
    tv.surplus_value +
        COALESCE(pf.position_flex_bonus_dollars, 0) +
        COALESCE(pu.prospect_upside_value, 0)
    as adjusted_surplus_value,
    -- Updated trade value tier based on adjusted value
    CASE
        WHEN (tv.surplus_value + COALESCE(pf.position_flex_bonus_dollars, 0) + COALESCE(pu.prospect_upside_value, 0)) > 35000000 THEN 'Elite Asset'
        WHEN (tv.surplus_value + COALESCE(pf.position_flex_bonus_dollars, 0) + COALESCE(pu.prospect_upside_value, 0)) > 20000000 THEN 'High Value'
        WHEN (tv.surplus_value + COALESCE(pf.position_flex_bonus_dollars, 0) + COALESCE(pu.prospect_upside_value, 0)) > 8000000 THEN 'Positive Value'
        WHEN (tv.surplus_value + COALESCE(pf.position_flex_bonus_dollars, 0) + COALESCE(pu.prospect_upside_value, 0)) > 0 THEN 'Slight Positive'
        WHEN (tv.surplus_value + COALESCE(pf.position_flex_bonus_dollars, 0) + COALESCE(pu.prospect_upside_value, 0)) > -10000000 THEN 'Slight Negative'
        ELSE 'Negative Asset'
    END as adjusted_trade_value_tier
FROM base_trade_value tv
LEFT JOIN position_flex pf
    ON tv.player_id = pf.player_id
LEFT JOIN prospect_upside pu
    ON tv.player_id = pu.player_id
ORDER BY adjusted_surplus_value DESC NULLS LAST
