-- Test that flexibility type matches actual number of positions
-- Returns rows that FAIL (dbt convention: 0 rows = pass)

SELECT
    player_name,
    total_positions,
    flexibility_type,
    'Has 3+ positions but type is ' || flexibility_type as failure_reason
FROM {{ ref('core_positional_flexibility_v4') }}
WHERE total_positions >= 3 AND flexibility_type != 'Multi-Position'

UNION ALL

SELECT
    player_name,
    total_positions,
    flexibility_type,
    'Has 2 positions but type is ' || flexibility_type
FROM {{ ref('core_positional_flexibility_v4') }}
WHERE total_positions = 2 AND flexibility_type != 'Two-Position'
