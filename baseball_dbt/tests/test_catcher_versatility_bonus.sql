-- Test that catchers who play multiple positions get 1.5x context multiplier
-- Returns rows that FAIL (dbt convention: 0 rows = pass)

SELECT
    player_name,
    primary_position,
    total_positions,
    positions_played,
    context_multiplier,
    'Catcher with ' || CAST(total_positions AS TEXT) || ' positions should have 1.5x multiplier, got ' || CAST(context_multiplier AS TEXT) as failure_reason
FROM {{ ref('core_positional_flexibility_v4') }}
WHERE primary_position = 'C'
  AND total_positions >= 2
  AND context_multiplier != 1.5
