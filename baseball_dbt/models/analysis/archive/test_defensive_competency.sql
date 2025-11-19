-- Test defensive competency calculations
-- Validates composite scores, percentiles, and tier assignments
{{ config(materialized='view') }}

WITH defensive_stats AS (
    SELECT
        player_id,
        player_name,
        position,
        composite_defensive_score,
        defensive_percentile,
        defensive_tier,
        defensive_multiplier,
        recent_games,
        career_games
    FROM {{ ref('core_defensive_competency') }}
),

-- Test 1: Verify percentile ranges (should be 0-100)
percentile_bounds_test AS (
    SELECT
        'Percentile Bounds' as test_name,
        COUNT(*) as total_players,
        SUM(CASE WHEN defensive_percentile < 0 OR defensive_percentile > 100 THEN 1 ELSE 0 END) as failures,
        MIN(defensive_percentile) as min_percentile,
        MAX(defensive_percentile) as max_percentile
    FROM defensive_stats
),

-- Test 2: Verify tier assignments match percentile thresholds
tier_assignment_test AS (
    SELECT
        'Tier Assignments' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN defensive_percentile >= 90 AND defensive_tier != 'Elite' THEN 1
            WHEN defensive_percentile >= 75 AND defensive_percentile < 90 AND defensive_tier != 'Above Average' THEN 1
            WHEN defensive_percentile >= 25 AND defensive_percentile < 75 AND defensive_tier != 'Average' THEN 1
            WHEN defensive_percentile >= 10 AND defensive_percentile < 25 AND defensive_tier != 'Below Average' THEN 1
            WHEN defensive_percentile < 10 AND defensive_tier != 'Poor' THEN 1
            ELSE 0
        END) as failures
    FROM defensive_stats
),

-- Test 3: Verify multiplier assignments match tiers
multiplier_assignment_test AS (
    SELECT
        'Multiplier Assignments' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN defensive_tier = 'Elite' AND defensive_multiplier != 1.0 THEN 1
            WHEN defensive_tier = 'Above Average' AND defensive_multiplier != 0.85 THEN 1
            WHEN defensive_tier = 'Average' AND defensive_multiplier != 0.7 THEN 1
            WHEN defensive_tier = 'Below Average' AND defensive_multiplier != 0.4 THEN 1
            WHEN defensive_tier = 'Poor' AND defensive_multiplier != 0.15 THEN 1
            ELSE 0
        END) as failures
    FROM defensive_stats
),

-- Test 4: Check for reasonable distribution across tiers by position
tier_distribution AS (
    SELECT
        position,
        COUNT(*) as total,
        SUM(CASE WHEN defensive_tier = 'Elite' THEN 1 ELSE 0 END) as elite_count,
        SUM(CASE WHEN defensive_tier = 'Above Average' THEN 1 ELSE 0 END) as above_avg_count,
        SUM(CASE WHEN defensive_tier = 'Average' THEN 1 ELSE 0 END) as avg_count,
        SUM(CASE WHEN defensive_tier = 'Below Average' THEN 1 ELSE 0 END) as below_avg_count,
        SUM(CASE WHEN defensive_tier = 'Poor' THEN 1 ELSE 0 END) as poor_count,
        ROUND(100.0 * SUM(CASE WHEN defensive_tier = 'Elite' THEN 1 ELSE 0 END) / COUNT(*), 1) as elite_pct
    FROM defensive_stats
    GROUP BY position
),

-- Test 5: Sample elite defenders (should include known good defenders)
elite_defenders AS (
    SELECT
        'Elite Defenders Sample' as test_name,
        player_name,
        position,
        defensive_percentile,
        defensive_tier,
        composite_defensive_score,
        recent_games
    FROM defensive_stats
    WHERE defensive_tier = 'Elite'
      AND recent_games >= 50
    ORDER BY composite_defensive_score DESC
    LIMIT 20
)

-- Combine all test results
SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       min_percentile, max_percentile
FROM percentile_bounds_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       NULL, NULL
FROM tier_assignment_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       NULL, NULL
FROM multiplier_assignment_test
