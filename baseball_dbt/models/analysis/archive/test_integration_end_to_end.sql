-- End-to-end integration test for positional flexibility
-- Validates that bonuses flow correctly through the entire pipeline
{{ config(materialized='view') }}

WITH player_valuations AS (
    SELECT
        player_id,
        player_name,
        team,
        position,
        war,
        flexibility_type,
        position_flex_bonus,
        prospect_fv,
        prospect_upside_bonus,
        player_value,
        valuation_method
    FROM {{ ref('mart_player_values_complete') }}
    WHERE war IS NOT NULL  -- Only projected players
),

flexibility_bonuses AS (
    SELECT
        player_name,
        position_flex_bonus_dollars
    FROM {{ ref('core_positional_flexibility_dollars') }}
),

-- Test 1: Verify position_flex_bonus matches core calculation
bonus_consistency_test AS (
    SELECT
        'Bonus Consistency' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN pv.position_flex_bonus IS NOT NULL
                 AND fb.position_flex_bonus_dollars IS NOT NULL
                 AND ABS(pv.position_flex_bonus - fb.position_flex_bonus_dollars) > 1 THEN 1
            ELSE 0
        END) as failures
    FROM player_valuations pv
    LEFT JOIN flexibility_bonuses fb
        ON pv.player_name = fb.player_name
    WHERE pv.flexibility_type IN ('Two-Position', 'Multi-Position')
),

-- Test 2: Verify single-position players have zero bonus
single_position_test AS (
    SELECT
        'Single Position Zero Bonus' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN position_flex_bonus > 0 THEN 1
            ELSE 0
        END) as failures
    FROM player_valuations
    WHERE flexibility_type = 'Single Position'
),

-- Test 3: Verify multi-position players have positive bonus
multi_position_test AS (
    SELECT
        'Multi-Position Positive Bonus' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN position_flex_bonus = 0 OR position_flex_bonus IS NULL THEN 1
            ELSE 0
        END) as failures
    FROM player_valuations
    WHERE flexibility_type IN ('Two-Position', 'Multi-Position')
),

-- Test 4: Sample player validation - known multi-position players
sample_players AS (
    SELECT
        'Known Multi-Position Players' as test_category,
        player_name,
        position,
        flexibility_type,
        ROUND(war, 2) as war,
        ROUND(position_flex_bonus / 1000000.0, 2) as flex_bonus_m,
        ROUND(player_value / 1000000.0, 1) as total_value_m
    FROM player_valuations
    WHERE player_name IN (
        'Mookie Betts',
        'Jazz Chisholm Jr.',
        'Cody Bellinger',
        'Kyle Tucker',
        'Whit Merrifield',
        'Tommy Edman',
        'Ozzie Albies',
        'Marcus Semien'
    )
    ORDER BY flex_bonus_m DESC
),

-- Test 5: Verify player_value includes all bonuses
total_value_test AS (
    SELECT
        player_name,
        war,
        position_flex_bonus,
        prospect_upside_bonus,
        player_value,
        -- Approximate check: player_value should be roughly WAR * $8M + bonuses
        -- (This is simplified, actual calculation uses progressive rates and surplus value)
        ROUND(ABS(player_value - (war * 8000000 + position_flex_bonus + prospect_upside_bonus)) / 1000000.0, 1) as value_diff_millions
    FROM player_valuations
    WHERE flexibility_type IN ('Two-Position', 'Multi-Position')
      AND position_flex_bonus > 1000000  -- Significant bonus only
    ORDER BY value_diff_millions DESC
    LIMIT 10
)

-- Combine test results
SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status
FROM bonus_consistency_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status
FROM single_position_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status
FROM multi_position_test
