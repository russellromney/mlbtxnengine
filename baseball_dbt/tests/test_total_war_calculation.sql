-- Test that total_adjusted_war = projected_war + flexibility_war_bonus
-- Returns rows that FAIL (dbt convention: 0 rows = pass)

SELECT
    player_name,
    projected_war,
    flexibility_war_bonus,
    total_adjusted_war,
    'Expected ' || CAST(ROUND(projected_war + flexibility_war_bonus, 2) AS TEXT) ||
    ' but got ' || CAST(ROUND(total_adjusted_war, 2) AS TEXT) as failure_reason
FROM {{ ref('core_positional_flexibility_dollars') }}
WHERE ABS(total_adjusted_war - (projected_war + flexibility_war_bonus)) > 0.02  -- Allow rounding tolerance
