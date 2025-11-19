-- Calculate trade value: surplus value of players (WAR above what they're paid)

{{ config(materialized='table') }}

WITH player_projections AS (
    SELECT
        player_id,
        player_name,
        team,
        war,
        player_type
    FROM {{ ref('stg_projections') }}
    WHERE system_id = '{{ var("projection_system", "steamer_2026") }}'
      AND projection_season = {{ var("target_season", 2026) }}
),

player_contracts AS (
    SELECT
        player_id,
        player_name,
        team_code,
        salary_2026,
        aav,
        years_total,
        end_season,
        contract_type
    FROM raw_contracts
    WHERE season = {{ var("target_season", 2026) }}
),

joined AS (
    SELECT
        COALESCE(p.player_id, c.player_id) AS player_id,
        COALESCE(p.player_name, c.player_name) AS player_name,
        COALESCE(p.team, c.team_code) AS team,
        p.player_type,
        p.war,
        c.salary_2026,
        c.aav,
        c.years_total AS years_remaining,
        c.end_season,
        c.contract_type,
        -- Calculate surplus value
        -- Rule of thumb: 1 WAR = $8M in free agent market
        -- Surplus = (WAR × $8M) - Salary
        (COALESCE(p.war, 0) * 8000000) - COALESCE(c.salary_2026, 0) AS surplus_value,
        -- Cost per WAR
        CASE
            WHEN p.war > 0 THEN c.salary_2026 / p.war
            ELSE NULL
        END AS cost_per_war
    FROM player_projections p
    FULL OUTER JOIN player_contracts c
        ON p.player_id = c.player_id
        OR (p.player_name = c.player_name AND p.team = c.team_code)
)

SELECT
    player_id,
    player_name,
    team,
    player_type,
    ROUND(war, 2) AS war,
    salary_2026,
    aav,
    years_remaining,
    end_season,
    contract_type,
    ROUND(surplus_value, 0) AS surplus_value,
    ROUND(cost_per_war, 0) AS cost_per_war,
    -- Trade value tier
    CASE
        WHEN surplus_value > 30000000 THEN 'Elite Asset'
        WHEN surplus_value > 15000000 THEN 'High Value'
        WHEN surplus_value > 5000000 THEN 'Positive Value'
        WHEN surplus_value > 0 THEN 'Slight Positive'
        WHEN surplus_value > -10000000 THEN 'Slight Negative'
        ELSE 'Negative Asset'
    END AS trade_value_tier,
    -- Tradability assessment
    CASE
        WHEN team = 'FA' THEN 'Free Agent'
        WHEN contract_type LIKE '%Arbitration%' THEN 'Arbitration - High Value'
        WHEN contract_type = 'Pre-Arbitration' THEN 'Pre-Arb - Highest Value'
        WHEN years_remaining >= 3 AND surplus_value > 10000000 THEN 'Long Control - Valuable'
        WHEN years_remaining <= 1 THEN 'Expiring - Rental'
        WHEN surplus_value < 0 THEN 'Bad Contract'
        ELSE 'Standard'
    END AS tradability
FROM joined
WHERE team != 'FA' OR war > 1  -- Exclude low-value free agents
ORDER BY surplus_value DESC NULLS LAST
