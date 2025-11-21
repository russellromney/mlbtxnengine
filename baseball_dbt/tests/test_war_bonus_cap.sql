-- Test that WAR bonus never exceeds 15% cap
-- Returns rows that FAIL (dbt convention: 0 rows = pass)

SELECT
    player_name,
    projected_war,
    flexibility_war_bonus,
    bonus_pct_of_war,
    'WAR bonus ' || CAST(ROUND(flexibility_war_bonus, 3) AS TEXT) ||
    ' exceeds 15% of ' || CAST(ROUND(projected_war, 2) AS TEXT) ||
    ' WAR (' || CAST(ROUND(bonus_pct_of_war, 1) AS TEXT) || '%)' as failure_reason
FROM {{ ref('core_positional_flexibility_dollars') }}
WHERE flexibility_war_bonus > (projected_war * 0.15 + 0.002)  -- Allow rounding tolerance (values are ROUND(x,3) and ROUND(y,2))
