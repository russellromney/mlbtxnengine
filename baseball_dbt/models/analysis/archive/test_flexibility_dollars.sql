-- Test positional flexibility dollar value calculations
-- Validates WAR bonus caps, progressive $/WAR rates, and dollar conversions
{{ config(materialized='view') }}

WITH flexibility_dollars AS (
    SELECT
        player_id,
        player_name,
        primary_position,
        projected_war,
        flexibility_premium_pct,
        flexibility_war_bonus,
        total_adjusted_war,
        position_flex_bonus_dollars,
        bonus_pct_of_war
    FROM {{ ref('core_positional_flexibility_dollars') }}
),

-- Test 1: Verify WAR bonus is capped at 15% of projected WAR
war_bonus_cap_test AS (
    SELECT
        'WAR Bonus 15% Cap' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN flexibility_war_bonus > (projected_war * 0.15 + 0.001) THEN 1  -- Allow tiny rounding
            ELSE 0
        END) as failures,
        ROUND(MAX(bonus_pct_of_war), 1) as max_bonus_pct
    FROM flexibility_dollars
),

-- Test 2: Verify total adjusted WAR = projected + bonus
war_sum_test AS (
    SELECT
        'Total WAR Calculation' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN ABS(total_adjusted_war - (projected_war + flexibility_war_bonus)) > 0.01 THEN 1
            ELSE 0
        END) as failures
    FROM flexibility_dollars
),

-- Test 3: Verify progressive $/WAR rates are applied correctly
-- Players with WAR 0-1 should get ~$10.6M/bonus WAR
-- Players with WAR 1-2 should get ~$7.2M/bonus WAR
-- Players with WAR 2+ should get ~$5.7M/bonus WAR
progressive_rate_test AS (
    SELECT
        'Progressive $/WAR Rates' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            -- Allow 5% tolerance for rounding and edge cases
            WHEN projected_war <= 1 AND ABS(position_flex_bonus_dollars - (flexibility_war_bonus * 10600000)) > (flexibility_war_bonus * 10600000 * 0.05) THEN 1
            WHEN projected_war > 1 AND projected_war <= 2 AND ABS(position_flex_bonus_dollars - (flexibility_war_bonus * 7200000)) > (flexibility_war_bonus * 7200000 * 0.05) THEN 1
            WHEN projected_war > 2 AND ABS(position_flex_bonus_dollars - (flexibility_war_bonus * 5700000)) > (flexibility_war_bonus * 5700000 * 0.05) THEN 1
            ELSE 0
        END) as failures
    FROM flexibility_dollars
    WHERE flexibility_war_bonus > 0.05  -- Only test meaningful bonuses
),

-- Test 4: Verify dollar values are positive and reasonable
dollar_bounds_test AS (
    SELECT
        'Dollar Value Bounds' as test_name,
        COUNT(*) as total_players,
        SUM(CASE
            WHEN position_flex_bonus_dollars < 0 THEN 1
            WHEN position_flex_bonus_dollars > 20000000 THEN 1  -- Cap at $20M (seems unreasonable for flexibility alone)
            ELSE 0
        END) as failures,
        ROUND(MAX(position_flex_bonus_dollars) / 1000000.0, 1) as max_bonus_millions
    FROM flexibility_dollars
),

-- Test 5: Sample high-value flexibility bonuses
high_value_sample AS (
    SELECT
        'High Value Flexibility Sample' as test_category,
        player_name,
        primary_position,
        ROUND(projected_war, 2) as war,
        ROUND(flexibility_premium_pct, 1) as flex_prem_pct,
        ROUND(flexibility_war_bonus, 3) as war_bonus,
        ROUND(position_flex_bonus_dollars / 1000000.0, 1) as bonus_millions,
        ROUND(bonus_pct_of_war, 1) as bonus_pct
    FROM flexibility_dollars
    ORDER BY position_flex_bonus_dollars DESC
    LIMIT 20
),

-- Test 6: Distribution by WAR tier
war_tier_distribution AS (
    SELECT
        CASE
            WHEN projected_war <= 1 THEN '0-1 WAR'
            WHEN projected_war <= 2 THEN '1-2 WAR'
            WHEN projected_war <= 3 THEN '2-3 WAR'
            ELSE '3+ WAR'
        END as war_tier,
        COUNT(*) as player_count,
        ROUND(AVG(flexibility_war_bonus), 3) as avg_war_bonus,
        ROUND(AVG(position_flex_bonus_dollars / 1000000.0), 1) as avg_bonus_millions,
        ROUND(MAX(position_flex_bonus_dollars / 1000000.0), 1) as max_bonus_millions
    FROM flexibility_dollars
    GROUP BY war_tier
    ORDER BY MIN(projected_war)
)

-- Combine test results
SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       'Max: ' || CAST(max_bonus_pct AS TEXT) || '%' as extra_info
FROM war_bonus_cap_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       NULL
FROM war_sum_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       NULL
FROM progressive_rate_test

UNION ALL

SELECT test_name, total_players, failures,
       CASE WHEN failures = 0 THEN 'PASS' ELSE 'FAIL' END as status,
       'Max: $' || CAST(max_bonus_millions AS TEXT) || 'M' as extra_info
FROM dollar_bounds_test
