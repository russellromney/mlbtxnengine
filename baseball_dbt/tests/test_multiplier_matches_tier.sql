-- Test that defensive multipliers match their tier assignments
-- Returns rows that FAIL (dbt convention: 0 rows = pass)

SELECT
    player_name,
    position,
    defensive_tier,
    defensive_multiplier,
    'Elite tier should have 1.0 multiplier, got ' || CAST(defensive_multiplier AS TEXT) as failure_reason
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_tier = 'Elite' AND defensive_multiplier != 1.0

UNION ALL

SELECT
    player_name,
    position,
    defensive_tier,
    defensive_multiplier,
    'Above Average tier should have 0.85 multiplier, got ' || CAST(defensive_multiplier AS TEXT)
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_tier = 'Above Average' AND defensive_multiplier != 0.85

UNION ALL

SELECT
    player_name,
    position,
    defensive_tier,
    defensive_multiplier,
    'Average tier should have 0.7 multiplier, got ' || CAST(defensive_multiplier AS TEXT)
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_tier = 'Average' AND defensive_multiplier != 0.7

UNION ALL

SELECT
    player_name,
    position,
    defensive_tier,
    defensive_multiplier,
    'Below Average tier should have 0.4 multiplier, got ' || CAST(defensive_multiplier AS TEXT)
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_tier = 'Below Average' AND defensive_multiplier != 0.4

UNION ALL

SELECT
    player_name,
    position,
    defensive_tier,
    defensive_multiplier,
    'Poor tier should have 0.15 multiplier, got ' || CAST(defensive_multiplier AS TEXT)
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_tier = 'Poor' AND defensive_multiplier != 0.15
