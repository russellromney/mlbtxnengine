-- Convert positional flexibility premium to WAR bonus and dollar value
-- Uses progressive $/WAR rates and 15% cap on WAR bonus
{{ config(materialized='table') }}

WITH player_projections AS (
    -- Get projected WAR for all players (batters only for now)
    -- Using 2026 Steamer projections as the default
    SELECT
        player_id,
        player_name,
        war as projected_war
    FROM {{ ref('stg_projections') }}
    WHERE war IS NOT NULL
      AND player_type = 'BAT'  -- Only batters have positions
      AND projection_season = 2026  -- Latest projection year
      AND system_id = 'steamer'  -- Single projection system
),

flexibility_premiums AS (
    -- Get flexibility premiums for multi-position players
    SELECT
        player_id,
        player_name,
        primary_position,
        total_positions,
        positions_played,
        flexibility_type,
        adjusted_flexibility_premium
    FROM {{ ref('core_positional_flexibility_v4') }}
),

-- Join WAR projections with flexibility
war_with_flexibility AS (
    SELECT
        COALESCE(pp.player_id, fp.player_id) as player_id,
        COALESCE(pp.player_name, fp.player_name) as player_name,
        pp.projected_war,
        fp.primary_position,
        fp.total_positions,
        fp.positions_played,
        fp.flexibility_type,
        COALESCE(fp.adjusted_flexibility_premium, 0) as flexibility_premium,

        -- Calculate WAR bonus (capped at 15% of base WAR)
        CASE
            WHEN (pp.projected_war * COALESCE(fp.adjusted_flexibility_premium, 0)) <= (pp.projected_war * 0.15)
            THEN pp.projected_war * COALESCE(fp.adjusted_flexibility_premium, 0)
            ELSE pp.projected_war * 0.15
        END as flexibility_war_bonus

    FROM player_projections pp
    LEFT JOIN flexibility_premiums fp
        ON pp.player_id = fp.player_id
),

-- Convert WAR bonus to dollars using progressive rates
flexibility_dollars AS (
    SELECT
        *,
        -- Progressive $/WAR valuation of the flexibility bonus
        -- (treating the bonus WAR as incremental to base WAR)
        CASE
            -- Most players' bonus will be small (< 0.5 WAR)
            -- Value at the marginal rate for their WAR tier

            -- 0-1 WAR players: bonus valued at $10.6M/WAR
            WHEN projected_war <= 1 THEN
                flexibility_war_bonus * 10600000

            -- 1-2 WAR players: bonus valued at $7.2M/WAR
            WHEN projected_war <= 2 THEN
                flexibility_war_bonus * 7200000

            -- 2-3 WAR players: bonus valued at $5.7M/WAR
            WHEN projected_war <= 3 THEN
                flexibility_war_bonus * 5700000

            -- 3+ WAR players: bonus valued at $5.7M/WAR (All-Star tier)
            ELSE
                flexibility_war_bonus * 5700000
        END as flexibility_dollar_bonus

    FROM war_with_flexibility
    WHERE projected_war IS NOT NULL
)

SELECT
    player_id,
    player_name,
    primary_position,
    total_positions,
    positions_played,
    flexibility_type,

    -- WAR metrics
    ROUND(projected_war, 2) as projected_war,
    ROUND(flexibility_premium * 100, 1) as flexibility_premium_pct,
    ROUND(flexibility_war_bonus, 3) as flexibility_war_bonus,
    ROUND(projected_war + flexibility_war_bonus, 2) as total_adjusted_war,

    -- Dollar value
    ROUND(flexibility_dollar_bonus, 0) as position_flex_bonus_dollars,

    -- Bonus as % of base value (for validation)
    ROUND(100.0 * flexibility_war_bonus / NULLIF(projected_war, 0), 1) as bonus_pct_of_war

FROM flexibility_dollars
WHERE flexibility_war_bonus > 0  -- Only include players with actual bonuses
ORDER BY flexibility_dollar_bonus DESC
