-- Test that defensive tiers match their percentile thresholds
-- Returns rows that FAIL (dbt convention: 0 rows = pass)

SELECT
    player_name,
    position,
    defensive_percentile,
    defensive_tier,
    'Expected Elite but got ' || defensive_tier as failure_reason
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_percentile >= 90 AND defensive_tier != 'Elite'

UNION ALL

SELECT
    player_name,
    position,
    defensive_percentile,
    defensive_tier,
    'Expected Above Average but got ' || defensive_tier
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_percentile >= 75 AND defensive_percentile < 90 AND defensive_tier != 'Above Average'

UNION ALL

SELECT
    player_name,
    position,
    defensive_percentile,
    defensive_tier,
    'Expected Average but got ' || defensive_tier
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_percentile >= 25 AND defensive_percentile < 75 AND defensive_tier != 'Average'

UNION ALL

SELECT
    player_name,
    position,
    defensive_percentile,
    defensive_tier,
    'Expected Below Average but got ' || defensive_tier
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_percentile >= 10 AND defensive_percentile < 25 AND defensive_tier != 'Below Average'

UNION ALL

SELECT
    player_name,
    position,
    defensive_percentile,
    defensive_tier,
    'Expected Poor but got ' || defensive_tier
FROM {{ ref('core_defensive_competency') }}
WHERE defensive_percentile < 10 AND defensive_tier != 'Poor'
