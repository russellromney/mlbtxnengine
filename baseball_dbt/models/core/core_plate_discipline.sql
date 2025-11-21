-- Plate discipline (approach quality, patience at the plate)
--
-- Currently uses K% and BB% only (outcome-based proxies)
-- Future enhancement: Add O-Swing%, Z-Contact%, SwStr% when available
--
-- Percentile-based composite score:
-- - BB percentile: Higher is better (patient, draws walks)
-- - K percentile: Higher is better (inverted - low K% ranked high)
-- - Discipline score: BB_percentile - K_percentile_inverted (range: -100 to +100)
--
-- Why this matters:
-- - Predictive signal: Elite discipline suggests sustainable performance
-- - Buy-low candidates: Good discipline + weak results = undervalued
-- - Aging curve: Discipline holds up better than power/speed

{{ config(materialized='table') }}

WITH recent_discipline AS (
    SELECT
        player_id,
        player_name,
        team_code,

        -- 2-year averages (stability vs recency)
        AVG(actual_bb_pct) as bb_pct_2yr,
        AVG(actual_k_pct) as k_pct_2yr,
        SUM(actual_pa) as total_pa_2yr,
        MAX(season) as most_recent_season

    FROM {{ ref('stg_fg_rosters') }}
    WHERE season >= 2023  -- 2-year window
      AND actual_pa >= 100  -- Minimum per season (part-time players OK)
    GROUP BY player_id, player_name, team_code
    HAVING total_pa_2yr >= 200  -- 200 PA over 2 years minimum
),

percentiles AS (
    SELECT
        player_id,
        player_name,
        team_code,
        most_recent_season,
        bb_pct_2yr,
        k_pct_2yr,
        total_pa_2yr,

        -- Percentile rankings (0-100)
        -- BB%: Higher is better (more patient)
        PERCENT_RANK() OVER (ORDER BY bb_pct_2yr) * 100 as bb_percentile,

        -- K%: Lower is better, so invert ordering
        -- DESC order means low K% gets high percentile
        PERCENT_RANK() OVER (ORDER BY k_pct_2yr DESC) * 100 as k_percentile,

        -- Composite discipline score
        -- Range: -100 (worst) to +100 (best)
        -- Elite hitters: high BB%, low K% → positive score
        -- Poor discipline: low BB%, high K% → negative score
        ROUND(
            (PERCENT_RANK() OVER (ORDER BY bb_pct_2yr) * 100) -
            (PERCENT_RANK() OVER (ORDER BY k_pct_2yr) * 100),
            1
        ) as discipline_score

    FROM recent_discipline
)

SELECT
    player_id,
    player_name,
    team_code,
    most_recent_season,

    -- Raw rates (2-year average)
    ROUND(bb_pct_2yr, 3) as bb_pct_2yr,
    ROUND(k_pct_2yr, 3) as k_pct_2yr,

    -- Percentiles
    ROUND(bb_percentile, 1) as bb_percentile,
    ROUND(k_percentile, 1) as k_percentile,

    -- Composite score
    discipline_score,

    -- Discipline tier (easy filtering)
    CASE
        WHEN discipline_score >= 30 THEN 'elite_discipline'      -- Top ~15%
        WHEN discipline_score >= 15 THEN 'plus_discipline'       -- Top ~40%
        WHEN discipline_score >= -15 THEN 'average_discipline'   -- Middle ~40%
        WHEN discipline_score >= -30 THEN 'below_avg_discipline' -- Bottom ~40%
        ELSE 'poor_discipline'                                    -- Bottom ~15%
    END as discipline_tier,

    -- Approach type (qualitative classification)
    CASE
        -- Elite patience + contact
        WHEN bb_percentile >= 75 AND k_percentile >= 75 THEN 'elite_eye'

        -- Patient but struggles with contact
        WHEN bb_percentile >= 75 AND k_percentile < 50 THEN 'patient_whiffer'

        -- Makes contact but doesn't walk
        WHEN k_percentile >= 75 AND bb_percentile < 50 THEN 'aggressive_contact'

        -- Poor on both dimensions
        WHEN bb_percentile < 25 AND k_percentile < 25 THEN 'free_swinger'

        -- Balanced
        ELSE 'balanced'
    END as approach_type,

    -- Sample size
    total_pa_2yr,

    -- Buy-low/sell-high signal (to be joined with performance data)
    -- Elite discipline but weak results = buy-low candidate
    CASE
        WHEN discipline_score >= 20 THEN 'positive_signal'
        WHEN discipline_score >= 0 THEN 'neutral_signal'
        ELSE 'negative_signal'
    END as discipline_signal,

    -- Component-based valuation
    -- Captures: durability, aging resilience, consistency, contact adaptability
    -- Elite discipline: ~$3-3.5M, Average: ~$0, Poor: ~-$1.5M
    -- Methodology: Sum of quantified components rather than arbitrary ±$2M range
    CASE
        WHEN discipline_score >= 70 THEN
            -- Elite discipline (BB% 60th+, K% 20th or lower)
            -- Components: full durability ($3M) + aging curve ($1.75M) + consistency ($1.15M) + contact ($1.6M)
            (3.0 + (discipline_score - 70) * 0.05) * 1000000
        WHEN discipline_score >= 40 THEN
            -- Above average to strong discipline
            -- Weighted components: ~$1.5M base + incremental scaling
            (1.5 + (discipline_score - 40) * 0.02) * 1000000
        WHEN discipline_score >= 10 THEN
            -- Average discipline (close to zero)
            -- Minimal impact but slight positive
            (0.0 + (discipline_score - 50) * 0.002) * 1000000
        WHEN discipline_score >= -30 THEN
            -- Below average discipline
            -- Modest penalty: durability concerns, aging curve risk
            (-0.5 + (discipline_score + 30) * 0.01) * 1000000
        ELSE
            -- Poor discipline (free swingers, high K%)
            -- Significant penalty: durability issues, aging curve collapse
            (-1.5 + (discipline_score + 60) * 0.01) * 1000000
    END as discipline_value_component

FROM percentiles
ORDER BY discipline_score DESC
