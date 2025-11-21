-- Position scarcity (supply/demand for quality players at each position)
--
-- Measures how rare quality production is at each position
-- Positions with fewer productive players command premium value
--
-- Key approach:
-- - Count players by position and WAR tier (2-year average)
-- - Calculate replacement level availability (how deep is the position?)
-- - Position scarcity premium: Rare quality = higher value
-- - Updates annually as talent distribution shifts
--
-- Why this matters:
-- - Market economics: Scarce positions command premium (C, SS, CF historically scarce)
-- - Trade value: Elite C > Elite 1B (scarcity premium)
-- - Positional flexibility: Multi-position players more valuable (access to scarce positions)
-- - Team building: Know which positions require premium investment vs. bargain hunting

{{ config(materialized='table') }}

WITH position_innings AS (
    -- Sum innings by player and position over 2023-2024
    SELECT
        player_id,
        player_name,
        position,
        SUM(innings) as total_innings
    FROM raw_fielding_stats
    WHERE season IN (2023, 2024)
      AND innings >= 50  -- Minimum meaningful innings
    GROUP BY player_id, player_name, position
),

player_positions AS (
    -- Determine primary position (position with most innings)
    SELECT
        player_id,
        player_name,
        position as primary_position,
        total_innings
    FROM (
        SELECT
            player_id,
            player_name,
            position,
            total_innings,
            ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY total_innings DESC) as rn
        FROM position_innings
    )
    WHERE rn = 1  -- Keep only the position with most innings
),

recent_performance AS (
    SELECT
        h.player_id,
        h.player_name,

        -- Get primary position from fielding data
        p.primary_position,

        -- 2-year WAR average (2023-2024)
        AVG(h.war) as war_2yr,
        SUM(h.pa) as total_pa_2yr

    FROM raw_historical_batting h
    INNER JOIN player_positions p
        ON h.player_id = p.player_id  -- Join on player_id for accuracy
    WHERE h.season IN (2023, 2024)  -- 2-year window
      AND h.pa >= 100  -- Minimum playing time per season
      AND p.primary_position IS NOT NULL
    GROUP BY h.player_id, h.player_name, p.primary_position
    HAVING total_pa_2yr >= 200  -- 200 PA over 2 years minimum
),

position_depth AS (
    SELECT
        primary_position,

        -- Total players at position with meaningful playing time
        COUNT(*) as total_players,

        -- Quality tiers (how many elite/star/solid players?)
        COUNT(CASE WHEN war_2yr >= 4.0 THEN 1 END) as elite_players,      -- 4+ WAR
        COUNT(CASE WHEN war_2yr >= 3.0 THEN 1 END) as star_players,       -- 3+ WAR
        COUNT(CASE WHEN war_2yr >= 2.0 THEN 1 END) as above_avg_players,  -- 2+ WAR
        COUNT(CASE WHEN war_2yr >= 1.0 THEN 1 END) as solid_players,      -- 1+ WAR
        COUNT(CASE WHEN war_2yr >= 0.0 THEN 1 END) as replacement_players,-- 0+ WAR

        -- Average WAR at position (position quality baseline)
        AVG(war_2yr) as avg_war_position,
        MAX(war_2yr) as max_war_position,
        MIN(war_2yr) as min_war_position

    FROM recent_performance
    WHERE primary_position != 'UTIL'  -- Exclude utility players (no clear position)
    GROUP BY primary_position
),

scarcity_metrics AS (
    SELECT
        primary_position,
        total_players,
        elite_players,
        star_players,
        above_avg_players,
        solid_players,
        replacement_players,

        ROUND(avg_war_position, 2) as avg_war_position,
        ROUND(max_war_position, 2) as max_war_position,

        -- Scarcity score (0-100 scale)
        -- Lower elite count = higher scarcity = higher score
        -- Inverted: Positions with fewer elite players get higher scores
        ROUND(
            100 * (1.0 - (CAST(elite_players AS REAL) / (SELECT MAX(elite_players) FROM position_depth))),
            1
        ) as elite_scarcity_score,

        -- Replacement depth score
        -- How many replacement-level players available?
        -- Lower count = thinner depth = higher premium
        ROUND(
            100 * (1.0 - (CAST(replacement_players AS REAL) / (SELECT MAX(replacement_players) FROM position_depth))),
            1
        ) as replacement_scarcity_score,

        -- Composite scarcity score
        -- Weighted: 60% elite scarcity + 40% replacement depth
        -- Higher score = scarcer position = higher premium
        ROUND(
            (
                0.6 * 100 * (1.0 - (CAST(elite_players AS REAL) / (SELECT MAX(elite_players) FROM position_depth))) +
                0.4 * 100 * (1.0 - (CAST(replacement_players AS REAL) / (SELECT MAX(replacement_players) FROM position_depth)))
            ),
            1
        ) as scarcity_score

    FROM position_depth
)

SELECT
    primary_position,
    total_players,
    elite_players,
    star_players,
    above_avg_players,
    solid_players,
    replacement_players,
    avg_war_position,
    max_war_position,
    elite_scarcity_score,
    replacement_scarcity_score,
    scarcity_score,

    -- Scarcity tier (easy filtering and value adjustments)
    CASE
        WHEN scarcity_score >= 70 THEN 'premium_scarcity'     -- Top-tier scarcity (C, SS, CF historically)
        WHEN scarcity_score >= 50 THEN 'elevated_scarcity'    -- Above-average scarcity
        WHEN scarcity_score >= 30 THEN 'average_scarcity'     -- Average market depth
        ELSE 'abundant_supply'                                 -- Deep position (1B, DH, corner OF)
    END as scarcity_tier,

    -- Value premium (scarcity multiplier for valuation)
    -- Scarcity score maps to 0.8× to 1.3× multiplier
    -- Premium positions get 1.2-1.3×, abundant positions get 0.8-0.9×
    ROUND(
        0.8 + (scarcity_score / 100.0) * 0.5,
        2
    ) as scarcity_multiplier,

    -- Elite availability ratio (what % of position players are elite?)
    ROUND(
        CAST(elite_players AS REAL) / NULLIF(total_players, 0),
        3
    ) as elite_availability_pct,

    -- Replacement depth ratio (what % are replacement-level?)
    ROUND(
        CAST(replacement_players AS REAL) / NULLIF(total_players, 0),
        3
    ) as replacement_depth_pct,

    -- Component-based position scarcity value adjustment
    -- Captures: market premium for scarce positions, positional value economics
    -- Premium scarcity (C, SS, CF): +$1-2M, Elevated: +$0.5-1M, Average: ~$0, Abundant (1B, DH): -$0.5-1M
    CASE
        WHEN scarcity_score >= 70 THEN
            -- Premium scarcity: +$1-2M (top-tier positions)
            (1000000.0 + (scarcity_score - 70) * 33333)
        WHEN scarcity_score >= 50 THEN
            -- Elevated scarcity: +$0.5-1M
            (500000.0 + (scarcity_score - 50) * 25000)
        WHEN scarcity_score >= 30 THEN
            -- Average scarcity: -$0.5M to +$0.5M (scaled linearly)
            ((scarcity_score - 30) * 25000 - 500000)
        ELSE
            -- Abundant supply: -$0.5M to -$1M (deep positions)
            (-500000.0 - (30 - scarcity_score) * 16667)
    END as position_scarcity_value_component

FROM scarcity_metrics
ORDER BY scarcity_score DESC  -- Scarcest positions first
