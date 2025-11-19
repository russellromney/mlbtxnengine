-- Enhanced trade values with position flexibility and prospect upside adjustments
{{ config(materialized='table') }}

WITH base_trade_value AS (
    SELECT * FROM {{ ref('mart_trade_values') }}
),

-- Get most recent position flexibility (2024 season)
position_flex AS (
    SELECT
        player_name,
        primary_position,
        positions_played,
        flexibility_score,
        flexibility_tier
    FROM {{ ref('core_player_positions') }}
    WHERE season = {{ var("target_season", 2026) }} - 1  -- Use last completed season
),

-- Get prospect upside
prospect_upside AS (
    SELECT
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
    -- Position flexibility data
    COALESCE(pf.primary_position, SUBSTR(tv.player_type, 1, INSTR(tv.player_type, ' ') - 1)) as position,
    COALESCE(pf.positions_played, 1) as positions_played,
    COALESCE(pf.flexibility_tier, 'Single Position') as flexibility_tier,
    -- Prospect upside data
    pu.best_rank as prospect_best_rank,
    pu.best_fv as prospect_fv,
    pu.best_prospect_tier,
    COALESCE(pu.upside_tier, 'Minimal Upside') as upside_tier,
    COALESCE(pu.prospect_upside_score, 0) as prospect_upside_score,
    -- Position flexibility bonus (in dollars)
    CASE
        WHEN pf.positions_played >= 4 THEN 5000000
        WHEN pf.positions_played = 3 THEN 3000000
        WHEN pf.positions_played = 2 THEN 2000000
        ELSE 0
    END as position_flex_bonus,
    -- Prospect upside bonus (already in dollars)
    COALESCE(pu.prospect_upside_value, 0) as prospect_upside_bonus,
    -- Adjusted surplus value
    tv.surplus_value
        + CASE
            WHEN pf.positions_played >= 4 THEN 5000000
            WHEN pf.positions_played = 3 THEN 3000000
            WHEN pf.positions_played = 2 THEN 2000000
            ELSE 0
          END
        + COALESCE(pu.prospect_upside_value, 0)
    as adjusted_surplus_value,
    -- Updated trade value tier based on adjusted value
    CASE
        WHEN (tv.surplus_value
              + CASE WHEN pf.positions_played >= 4 THEN 5000000 WHEN pf.positions_played = 3 THEN 3000000 WHEN pf.positions_played = 2 THEN 2000000 ELSE 0 END
              + COALESCE(pu.prospect_upside_value, 0)) > 35000000 THEN 'Elite Asset'
        WHEN (tv.surplus_value
              + CASE WHEN pf.positions_played >= 4 THEN 5000000 WHEN pf.positions_played = 3 THEN 3000000 WHEN pf.positions_played = 2 THEN 2000000 ELSE 0 END
              + COALESCE(pu.prospect_upside_value, 0)) > 20000000 THEN 'High Value'
        WHEN (tv.surplus_value
              + CASE WHEN pf.positions_played >= 4 THEN 5000000 WHEN pf.positions_played = 3 THEN 3000000 WHEN pf.positions_played = 2 THEN 2000000 ELSE 0 END
              + COALESCE(pu.prospect_upside_value, 0)) > 8000000 THEN 'Positive Value'
        WHEN (tv.surplus_value
              + CASE WHEN pf.positions_played >= 4 THEN 5000000 WHEN pf.positions_played = 3 THEN 3000000 WHEN pf.positions_played = 2 THEN 2000000 ELSE 0 END
              + COALESCE(pu.prospect_upside_value, 0)) > 0 THEN 'Slight Positive'
        WHEN (tv.surplus_value
              + CASE WHEN pf.positions_played >= 4 THEN 5000000 WHEN pf.positions_played = 3 THEN 3000000 WHEN pf.positions_played = 2 THEN 2000000 ELSE 0 END
              + COALESCE(pu.prospect_upside_value, 0)) > -10000000 THEN 'Slight Negative'
        ELSE 'Negative Asset'
    END as adjusted_trade_value_tier
FROM base_trade_value tv
LEFT JOIN position_flex pf
    ON tv.player_name = pf.player_name
LEFT JOIN prospect_upside pu
    ON tv.player_name = pu.player_name
ORDER BY adjusted_surplus_value DESC NULLS LAST
