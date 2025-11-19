-- Test positional flexibility calculations
-- Validates position rankings, premiums, and context multipliers
{{ config(materialized='view') }}

WITH flexibility_data AS (
    SELECT
        player_id,
        player_name,
        primary_position,
        total_positions,
        flexibility_type,
        positions_played,
        can_play_premium,
        can_play_if,
        can_play_of,
        flexibility_score,
        primary_position_value,
        flexibility_premium_pct,
        context_multiplier,
        adjusted_flexibility_premium
    FROM {{ ref('core_positional_flexibility_v4') }}
),

-- Test 1: Verify flexibility type matches position count
flexibility_type_test AS (
    SELECT
        'Flexibility Type Consistency' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN total_positions >= 3 AND flexibility_type != 'Multi-Position' THEN 1
            WHEN total_positions = 2 AND flexibility_type != 'Two-Position' THEN 1
            WHEN total_positions = 1 AND flexibility_type != 'Single Position' THEN 1
            ELSE 0
        END) as failures
    FROM flexibility_data
),

-- Test 2: Verify context multipliers are in reasonable bounds
context_multiplier_test AS (
    SELECT
        'Context Multiplier Bounds' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN context_multiplier < 0.5 OR context_multiplier > 2.0 THEN 1
            ELSE 0
        END) as failures,
        ROUND(MIN(context_multiplier), 2) as min_multiplier,
        ROUND(MAX(context_multiplier), 2) as max_multiplier
    FROM flexibility_data
),

-- Test 3: Verify catchers who play multiple positions get 1.5x multiplier
catcher_versatility_test AS (
    SELECT
        'Catcher Versatility Bonus' as test_name,
        COUNT(*) as total_catchers,
        SUM(CASE
            WHEN context_multiplier != 1.5 THEN 1
            ELSE 0
        END) as failures
    FROM flexibility_data
    WHERE primary_position = 'C'
      AND total_positions >= 2
),

-- Test 4: Verify premium position flags are logical
premium_flags_test AS (
    SELECT
        'Premium Position Flags' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            -- If playing C, SS, CF, or 2B, should have premium flag
            WHEN positions_played LIKE '%C%' AND can_play_premium = 0 THEN 1
            WHEN positions_played LIKE '%SS%' AND can_play_premium = 0 THEN 1
            WHEN positions_played LIKE '%CF%' AND can_play_premium = 0 THEN 1
            WHEN positions_played LIKE '%2B%' AND can_play_premium = 0 THEN 1
            ELSE 0
        END) as failures
    FROM flexibility_data
),

-- Test 5: Sample high-value multi-position players
high_flexibility_sample AS (
    SELECT
        'High Flexibility Sample' as test_category,
        player_name,
        primary_position,
        total_positions,
        positions_played,
        flexibility_premium_pct,
        context_multiplier,
        adjusted_flexibility_premium
    FROM flexibility_data
    WHERE total_positions >= 3
      OR adjusted_flexibility_premium >= 0.15
    ORDER BY adjusted_flexibility_premium DESC
    LIMIT 15
),

-- Test 6: Verify flexibility score is always >= primary position value
flexibility_score_test AS (
    SELECT
        'Flexibility Score >= Primary' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN flexibility_score < primary_position_value - 0.01 THEN 1  -- Allow tiny float rounding
            ELSE 0
        END) as failures
    FROM flexibility_data
)

-- Combine test results
SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       NULL as extra_info
FROM flexibility_type_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       'Min: ' || CAST(min_multiplier AS TEXT) || ', Max: ' || CAST(max_multiplier AS TEXT)
FROM context_multiplier_test

UNION ALL

SELECT test_name, total_catchers as total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       NULL
FROM catcher_versatility_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       NULL
FROM premium_flags_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       NULL
FROM flexibility_score_test
