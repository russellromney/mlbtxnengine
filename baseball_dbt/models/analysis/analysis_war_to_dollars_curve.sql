-- Non-linear WAR-to-dollar conversion function based on actual contract data
-- Stars get better $/WAR rates than role players
{{ config(materialized='table') }}

WITH war_tiers AS (
    SELECT
        CASE
            WHEN war >= 5 THEN '5+ WAR (Star)'
            WHEN war >= 3 THEN '3-5 WAR (All-Star)'
            WHEN war >= 2 THEN '2-3 WAR (Starter)'
            WHEN war >= 1 THEN '1-2 WAR (Role Player)'
            ELSE '0-1 WAR (Replacement)'
        END as war_tier,
        war,
        aav,
        aav / NULLIF(war, 0) as dollars_per_war
    FROM {{ ref('mart_trade_values') }}
    WHERE war > 0 AND aav > 0
),

tier_averages AS (
    SELECT
        war_tier,
        COUNT(*) as players,
        ROUND(AVG(aav), 0) as avg_salary,
        ROUND(AVG(war), 2) as avg_war,
        ROUND(AVG(dollars_per_war), 0) as avg_dollars_per_war,
        -- Use median midpoint for WAR range
        CASE war_tier
            WHEN '5+ WAR (Star)' THEN 5.5
            WHEN '3-5 WAR (All-Star)' THEN 4.0
            WHEN '2-3 WAR (Starter)' THEN 2.5
            WHEN '1-2 WAR (Role Player)' THEN 1.5
            ELSE 0.5
        END as tier_midpoint_war
    FROM war_tiers
    GROUP BY war_tier
)

SELECT
    war_tier,
    players,
    avg_salary,
    avg_war,
    avg_dollars_per_war,
    tier_midpoint_war,

    -- Dollar value function: WAR × $/WAR for that tier
    ROUND(tier_midpoint_war * avg_dollars_per_war, 0) as tier_value

FROM tier_averages
ORDER BY avg_war DESC
