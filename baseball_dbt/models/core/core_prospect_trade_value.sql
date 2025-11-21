-- Prospect trade value (what does it cost to acquire prospects?)
--
-- Converts prospect rankings into dollar values for trade evaluation
-- Uses exponential FV → dollar curve (top prospects worth WAY more)
-- Adjusts for risk, ETA, and team competitive window
--
-- Key decisions (see docs/prospect_trade_value_methodology.md):
-- 1. FV → $$ curve: Exponential (talent is right-tail distributed)
-- 2. Primary metric: MLB ranking tiers (talent concentration at top)
-- 3. Risk discount: 15%/30% for Med/High risk
-- 4. ETA discount: Linear 10% per year
-- 5. Team context: 0.5× (win-now) to 1.5× (rebuilding)

{{ config(materialized='table') }}

WITH prospect_rankings AS (
    SELECT
        player_id,
        player_name,
        team_code,
        position,
        ranking_year,
        mlb_rank,
        fv,
        risk,
        eta,

        -- Ranking tier (talent is right-tail distributed)
        CASE
            WHEN mlb_rank <= 10 THEN 'top_10'
            WHEN mlb_rank <= 30 THEN 'top_30'
            WHEN mlb_rank <= 50 THEN 'top_50'
            WHEN mlb_rank <= 100 THEN 'top_100'
            ELSE 'fringe'
        END as ranking_tier

    FROM {{ ref('stg_prospects_unified') }}
    WHERE ranking_year = 2025  -- Most recent rankings
      AND mlb_rank IS NOT NULL
),

base_values AS (
    SELECT
        p.*,

        -- Exponential FV → base dollar value curve
        -- Top prospects worth exponentially more than mid-tier
        CASE
            WHEN p.fv >= 65 THEN 100000000  -- $100M (generational talent)
            WHEN p.fv >= 60 THEN 60000000   -- $60M (elite prospect)
            WHEN p.fv >= 55 THEN 30000000   -- $30M (very good prospect)
            WHEN p.fv >= 50 THEN 15000000   -- $15M (solid prospect)
            WHEN p.fv >= 45 THEN 5000000    -- $5M (fringe prospect)
            ELSE 2000000                     -- $2M (org depth)
        END as base_value_fv,

        -- Ranking-based tier multiplier (concentration at top)
        CASE
            WHEN p.ranking_tier = 'top_10' THEN 1.5   -- Top 10 worth 50% more
            WHEN p.ranking_tier = 'top_30' THEN 1.2   -- Top 30 worth 20% more
            WHEN p.ranking_tier = 'top_50' THEN 1.0   -- Top 50 neutral
            WHEN p.ranking_tier = 'top_100' THEN 0.8  -- 51-100 discounted
            ELSE 0.5                                   -- Fringe heavily discounted
        END as ranking_multiplier,

        -- Risk adjustment (prospect uncertainty)
        CASE
            WHEN p.risk = 'Low' THEN 1.0     -- No discount for safe prospects
            WHEN p.risk = 'Med' THEN 0.85    -- 15% discount for medium risk
            WHEN p.risk = 'High' THEN 0.7    -- 30% discount for high risk
            ELSE 0.85                         -- Default to medium
        END as risk_multiplier,

        -- ETA discount (time to MLB - linear 10% per year)
        CASE
            WHEN p.eta <= 2025 THEN 1.0      -- MLB-ready now
            WHEN p.eta = 2026 THEN 0.9       -- 1 year away: 10% discount
            WHEN p.eta = 2027 THEN 0.8       -- 2 years away: 20% discount
            WHEN p.eta >= 2028 THEN 0.7      -- 3+ years away: 30% discount
            ELSE 0.9                          -- Default
        END as eta_multiplier

    FROM prospect_rankings p
),

team_context AS (
    SELECT
        team_code,
        window_status,

        -- Team competitive window multiplier
        -- Win-now teams discount prospects heavily (need MLB production NOW)
        -- Rebuilding teams premium prospects (have time to develop)
        CASE
            WHEN window_status = 'win_now' THEN 0.5      -- Prospects worth half
            WHEN window_status = 'contending' THEN 0.75  -- Slight discount
            WHEN window_status = 'opening' THEN 1.0      -- Neutral
            WHEN window_status = 'rebuilding' THEN 1.5   -- Prospects worth 50% more
            ELSE 1.0
        END as team_window_multiplier

    FROM {{ ref('mart_team_competitive_windows') }}
)

SELECT
    b.player_id,
    b.player_name,
    b.team_code,
    b.position,
    b.mlb_rank,
    b.ranking_tier,
    b.fv,
    b.risk,
    b.eta,

    -- Base value components
    b.base_value_fv as base_value,
    ROUND(b.base_value_fv * b.ranking_multiplier) as base_value_with_ranking,

    -- Multipliers
    b.ranking_multiplier,
    b.risk_multiplier,
    b.eta_multiplier,
    COALESCE(tc.team_window_multiplier, 1.0) as team_window_multiplier,
    tc.window_status,

    -- Final trade value (neutral team context)
    ROUND(
        b.base_value_fv *
        b.ranking_multiplier *
        b.risk_multiplier *
        b.eta_multiplier
    ) as trade_value_neutral,

    -- Trade value adjusted for team context
    ROUND(
        b.base_value_fv *
        b.ranking_multiplier *
        b.risk_multiplier *
        b.eta_multiplier *
        COALESCE(tc.team_window_multiplier, 1.0)
    ) as trade_value_team_adjusted,

    -- Value tier for easy filtering
    CASE
        WHEN (
            b.base_value_fv *
            b.ranking_multiplier *
            b.risk_multiplier *
            b.eta_multiplier
        ) >= 60000000 THEN 'elite_asset'
        WHEN (
            b.base_value_fv *
            b.ranking_multiplier *
            b.risk_multiplier *
            b.eta_multiplier
        ) >= 30000000 THEN 'premium_asset'
        WHEN (
            b.base_value_fv *
            b.ranking_multiplier *
            b.risk_multiplier *
            b.eta_multiplier
        ) >= 15000000 THEN 'strong_asset'
        WHEN (
            b.base_value_fv *
            b.ranking_multiplier *
            b.risk_multiplier *
            b.eta_multiplier
        ) >= 5000000 THEN 'solid_asset'
        ELSE 'depth_piece'
    END as value_tier

FROM base_values b
LEFT JOIN team_context tc ON b.team_code = tc.team_code
ORDER BY trade_value_neutral DESC
