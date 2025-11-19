-- Test that total flexibility score is always >= primary position value
-- Returns rows that FAIL (dbt convention: 0 rows = pass)

SELECT
    player_name,
    primary_position,
    total_positions,
    flexibility_score,
    primary_position_value,
    'Flexibility score ' || CAST(ROUND(flexibility_score, 1) AS TEXT) ||
    ' is less than primary value ' || CAST(ROUND(primary_position_value, 1) AS TEXT) as failure_reason
FROM {{ ref('core_positional_flexibility_v4') }}
WHERE flexibility_score < primary_position_value - 0.01  -- Allow tiny float rounding
