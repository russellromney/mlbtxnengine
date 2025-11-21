-- Performance History (Tier 2 Factor #2)
--
-- Track record assessment - sample size and consistency
--
-- Why this matters:
-- - Established players (3+ years, 1500+ PA) = reliable projections
-- - Small sample players = higher uncertainty, lower trade value
-- - Consistency matters - stable performers > volatile performers
--
-- Approach:
-- - Calculate career PA/IP totals
-- - Count seasons played (min PA/IP threshold)
-- - Measure performance consistency (WAR std dev)
-- - Assign reliability tier and adjustment
--
-- Value impact:
-- - Established track record: +5-10% value (lower risk)
-- - Limited track record: -10-20% value (higher uncertainty)
-- - Rookie/unproven: -20-30% value (extreme uncertainty)

{{ config(materialized='table') }}

WITH player_batting_history AS (
    SELECT
        player_id,
        player_name,
        COUNT(DISTINCT season) as seasons_played,
        SUM(pa) as career_pa,
        SUM(ab) as career_ab,
        AVG(war) as avg_war,
        MAX(war) - MIN(war) as war_range,  -- Volatility measure
        MIN(season) as first_season,
        MAX(season) as last_season
    FROM raw_historical_batting
    WHERE pa >= 100  -- Meaningful playing time
    GROUP BY player_id, player_name
),

player_pitching_history AS (
    SELECT
        player_id,
        player_name,
        COUNT(DISTINCT season) as seasons_played,
        SUM(ip) as career_ip,
        AVG(war) as avg_war,
        MAX(war) - MIN(war) as war_range,  -- Volatility measure
        MIN(season) as first_season,
        MAX(season) as last_season
    FROM raw_historical_pitching
    WHERE ip >= 20  -- Meaningful pitching time
    GROUP BY player_id, player_name
),

-- Combine batting and pitching
combined_history AS (
    SELECT
        player_id,
        player_name,
        seasons_played,
        career_pa as sample_size,
        'hitter' as player_type,
        avg_war,
        war_range,
        first_season,
        last_season
    FROM player_batting_history

    UNION ALL

    SELECT
        player_id,
        player_name,
        seasons_played,
        career_ip as sample_size,
        'pitcher' as player_type,
        avg_war,
        war_range,
        first_season,
        last_season
    FROM player_pitching_history
)

SELECT
    player_id,
    player_name,
    player_type,
    seasons_played,
    sample_size,
    avg_war,
    war_range,
    first_season,
    last_season,
    (last_season - first_season + 1) as career_span_years,

    -- Reliability score (0-100)
    -- Based on seasons played and sample size
    CASE player_type
        WHEN 'hitter' THEN
            CASE
                WHEN (seasons_played * 20) + (sample_size / 30) > 100 THEN 100
                ELSE (seasons_played * 20) + (sample_size / 30)
            END
        WHEN 'pitcher' THEN
            CASE
                WHEN (seasons_played * 20) + (sample_size / 4) > 100 THEN 100
                ELSE (seasons_played * 20) + (sample_size / 4)
            END
    END as reliability_score,

    -- Consistency score (inverse of volatility)
    -- Low WAR range = high consistency
    CASE
        WHEN war_range IS NULL OR war_range = 0 THEN 100
        WHEN war_range < 2.0 THEN 90
        WHEN war_range < 4.0 THEN 75
        WHEN war_range < 6.0 THEN 60
        ELSE 40
    END as consistency_score,

    -- Track record tier
    CASE
        WHEN seasons_played >= 5 AND
             ((player_type = 'hitter' AND sample_size >= 2000) OR
              (player_type = 'pitcher' AND sample_size >= 400))
        THEN 'elite_track_record'

        WHEN seasons_played >= 3 AND
             ((player_type = 'hitter' AND sample_size >= 1000) OR
              (player_type = 'pitcher' AND sample_size >= 200))
        THEN 'established'

        WHEN seasons_played >= 2 AND
             ((player_type = 'hitter' AND sample_size >= 500) OR
              (player_type = 'pitcher' AND sample_size >= 100))
        THEN 'developing'

        WHEN seasons_played >= 1
        THEN 'limited_sample'

        ELSE 'unproven'
    END as track_record_tier,

    -- Value adjustment multiplier
    -- Established players get bonus, unproven get penalty
    CASE
        -- Elite track record: +10% value (low risk)
        WHEN seasons_played >= 5 AND
             ((player_type = 'hitter' AND sample_size >= 2000) OR
              (player_type = 'pitcher' AND sample_size >= 400))
        THEN 1.10

        -- Established: +5% value (moderate confidence)
        WHEN seasons_played >= 3 AND
             ((player_type = 'hitter' AND sample_size >= 1000) OR
              (player_type = 'pitcher' AND sample_size >= 200))
        THEN 1.05

        -- Developing: neutral (0% adjustment)
        WHEN seasons_played >= 2 AND
             ((player_type = 'hitter' AND sample_size >= 500) OR
              (player_type = 'pitcher' AND sample_size >= 100))
        THEN 1.00

        -- Limited sample: -10% value (higher risk)
        WHEN seasons_played >= 1
        THEN 0.90

        -- Unproven/rookie: -20% value (very high risk)
        ELSE 0.80
    END as track_record_multiplier,

    -- Consistency adjustment (separate from track record)
    -- Stable performers slightly more valuable
    CASE
        WHEN war_range IS NULL THEN 1.00    -- Not enough data
        WHEN war_range < 2.0 THEN 1.03       -- Very consistent: +3%
        WHEN war_range < 4.0 THEN 1.00       -- Normal: neutral
        WHEN war_range < 6.0 THEN 0.97       -- Volatile: -3%
        ELSE 0.95                             -- Very volatile: -5%
    END as consistency_multiplier

FROM combined_history
ORDER BY reliability_score DESC, seasons_played DESC
