-- Test that position_flex_bonus matches between core and mart models
-- Returns rows that FAIL (dbt convention: 0 rows = pass)

WITH mart_values AS (
    SELECT
        player_id,
        player_name,
        position_flex_bonus as mart_bonus
    FROM {{ ref('mart_player_values_complete') }}
    WHERE flexibility_type IN ('Two-Position', 'Multi-Position')
),

core_values AS (
    SELECT
        player_id,
        player_name,
        position_flex_bonus_dollars as core_bonus
    FROM {{ ref('core_positional_flexibility_dollars') }}
)

SELECT
    mv.player_id,
    mv.player_name,
    mv.mart_bonus,
    cv.core_bonus,
    'Mart bonus $' || CAST(ROUND(mv.mart_bonus / 1000000.0, 2) AS TEXT) || 'M ' ||
    'does not match core bonus $' || CAST(ROUND(cv.core_bonus / 1000000.0, 2) AS TEXT) || 'M' as failure_reason
FROM mart_values mv
INNER JOIN core_values cv ON mv.player_id = cv.player_id
WHERE ABS(mv.mart_bonus - cv.core_bonus) > 1  -- Allow $1 rounding difference
