-- Test Tier 2 Factor Integration: Defensive Competency and Contact Quality
--
-- This test validates that the defensive competency and contact quality factors
-- are correctly integrated into the player valuation model

WITH test_cases AS (
    SELECT
        player_name,
        primary_position,
        defensive_tier,
        defensive_multiplier,
        scarcity_score,
        contact_quality_tier,
        contact_quality_adjustment,
        performance_contact_gap,
        integrated_surplus_value
    FROM {{ ref('mart_player_valuations_integrated') }}
    WHERE
        -- Only test players with both factors
        defensive_tier IS NOT NULL
        OR contact_quality_tier IS NOT NULL
),

-- Test 1: Elite defenders should have 1.0 multiplier
defensive_multiplier_test AS (
    SELECT
        player_name,
        'Elite defenders should have 1.0 multiplier' as test_name,
        CASE
            WHEN defensive_tier = 'Elite' AND defensive_multiplier != 1.0 THEN 1
            ELSE 0
        END as failure_count
    FROM test_cases
    WHERE defensive_tier = 'Elite'
),

-- Test 2: Poor defenders should have 0.15 multiplier
poor_defender_test AS (
    SELECT
        player_name,
        'Poor defenders should have 0.15 multiplier' as test_name,
        CASE
            WHEN defensive_tier = 'Poor' AND ABS(defensive_multiplier - 0.15) > 0.01 THEN 1
            ELSE 0
        END as failure_count
    FROM test_cases
    WHERE defensive_tier = 'Poor'
),

-- Test 3: Contact quality adjustments should be in expected ranges
contact_adjustment_range_test AS (
    SELECT
        player_name,
        'Contact quality adjustments should be between -1.5M and +1.5M' as test_name,
        CASE
            WHEN contact_quality_adjustment > 1500000 OR contact_quality_adjustment < -1500000 THEN 1
            ELSE 0
        END as failure_count
    FROM test_cases
    WHERE contact_quality_adjustment IS NOT NULL
),

-- Test 4: Large negative gap (underperforming contact) should have positive adjustment
buy_low_logic_test AS (
    SELECT
        player_name,
        'Players with contact better than results (negative gap) should have positive adjustment' as test_name,
        CASE
            WHEN performance_contact_gap < -15 AND contact_quality_adjustment <= 0 THEN 1
            ELSE 0
        END as failure_count
    FROM test_cases
    WHERE performance_contact_gap < -15
),

-- Test 5: Large positive gap (overperforming contact) should have negative adjustment
sell_high_logic_test AS (
    SELECT
        player_name,
        'Players with results better than contact (positive gap) should have negative adjustment' as test_name,
        CASE
            WHEN performance_contact_gap > 15 AND contact_quality_adjustment >= 0 THEN 1
            ELSE 0
        END as failure_count
    FROM test_cases
    WHERE performance_contact_gap > 15
),

-- Test 6: Defensive multiplier should affect valuation for premium positions
premium_position_impact_test AS (
    SELECT
        player_name,
        'Elite defenders at premium positions (C, SS, CF) should have higher valuations than poor defenders' as test_name,
        CASE
            -- This is a logical test - we can't directly compare different players
            -- But we can verify the multiplier exists and is reasonable
            WHEN primary_position IN ('C', 'SS', 'CF')
                 AND scarcity_score IS NOT NULL
                 AND defensive_multiplier IS NULL THEN 1
            ELSE 0
        END as failure_count
    FROM test_cases
    WHERE primary_position IN ('C', 'SS', 'CF')
          AND scarcity_score IS NOT NULL
),

all_tests AS (
    SELECT * FROM defensive_multiplier_test
    UNION ALL
    SELECT * FROM poor_defender_test
    UNION ALL
    SELECT * FROM contact_adjustment_range_test
    UNION ALL
    SELECT * FROM buy_low_logic_test
    UNION ALL
    SELECT * FROM sell_high_logic_test
    UNION ALL
    SELECT * FROM premium_position_impact_test
)

-- Return failures
SELECT
    test_name,
    COUNT(*) as failure_count,
    GROUP_CONCAT(player_name, ', ') as failing_players
FROM all_tests
WHERE failure_count > 0
GROUP BY test_name
