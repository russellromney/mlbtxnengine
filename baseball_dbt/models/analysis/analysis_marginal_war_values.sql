-- Marginal WAR value curve: each additional WAR is worth MORE
-- Based on actual contract data showing stars are underpaid
{{ config(materialized='table') }}

WITH marginal_rates AS (
    -- Progressive $/WAR rates (each tier's marginal rate)
    SELECT 0 as war_floor, 1 as war_ceiling, 10600000 as marginal_rate, '0-1 WAR (Replacement)' as tier
    UNION ALL SELECT 1, 2, 7200000, '1-2 WAR (Role Player)'
    UNION ALL SELECT 2, 3, 5700000, '2-3 WAR (Starter)'
    UNION ALL SELECT 3, 5, 5700000, '3-5 WAR (All-Star)'
    UNION ALL SELECT 5, 10, 5600000, '5+ WAR (Star)'
)

SELECT
    tier,
    war_floor,
    war_ceiling,
    marginal_rate,

    -- Example: value of a player at the ceiling of this tier
    CASE
        WHEN war_ceiling = 1 THEN marginal_rate
        WHEN war_ceiling = 2 THEN 10600000 + marginal_rate
        WHEN war_ceiling = 3 THEN 10600000 + 7200000 + marginal_rate
        WHEN war_ceiling = 5 THEN 10600000 + 7200000 + (3 * 5700000)
        ELSE 10600000 + 7200000 + (3 * 5700000) + (5 * 5600000)
    END as cumulative_value_at_ceiling

FROM marginal_rates
ORDER BY war_floor
