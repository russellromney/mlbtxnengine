-- Progressive prospect valuations: each incremental WAR valued at marginal rate
-- Stars get exponentially more valuable because marginal $/WAR improves
{{ config(materialized='table') }}

WITH fangraphs_fv_ceilings AS (
    SELECT '60+ Elite' as fv_tier, 5.0 as fg_ceiling_war
    UNION ALL SELECT '55-60 High', 4.0
    UNION ALL SELECT '50-55 Solid', 3.0
    UNION ALL SELECT '45-50 Moderate', 2.0
    UNION ALL SELECT '40-45 Fringe', 1.0
    UNION ALL SELECT '35-40 Deep', 0.5
),

historical_outcomes AS (
    SELECT
        fv_tier,
        CAST(REPLACE(pct_became_regular, '%', '') AS REAL) / 100.0 as p_regular,
        mean_peak_war,
        median_peak_war
    FROM {{ ref('analysis_prospect_outcomes_v2') }}
),

-- Calculate progressive value for each WAR level
war_progressive_values AS (
    SELECT
        ho.fv_tier,
        fg.fg_ceiling_war,
        ho.mean_peak_war,

        -- Progressive value calculation:
        -- 1st WAR: $10.6M (0→1)
        -- 2nd WAR: $7.2M  (1→2)
        -- 3rd WAR: $5.7M  (2→3)
        -- 4th+ WAR: $5.7M each (3+)

        -- Apply 20% injury discount to final WAR estimate
        ROUND(ho.mean_peak_war * 0.80, 2) as injury_adjusted_war,

        -- Calculate total value using progressive rates
        ROUND(
            CASE
                -- FV 35-40: 0-1 WAR
                WHEN ho.mean_peak_war * 0.80 <= 1 THEN
                    (ho.mean_peak_war * 0.80) * 10600000

                -- FV 40-45: 1-2 WAR
                WHEN ho.mean_peak_war * 0.80 <= 2 THEN
                    10600000 + ((ho.mean_peak_war * 0.80 - 1) * 7200000)

                -- FV 45-50: 2-3 WAR
                WHEN ho.mean_peak_war * 0.80 <= 3 THEN
                    10600000 + 7200000 + ((ho.mean_peak_war * 0.80 - 2) * 5700000)

                -- FV 50-55: 3-4 WAR
                WHEN ho.mean_peak_war * 0.80 <= 4 THEN
                    10600000 + 7200000 + 5700000 + ((ho.mean_peak_war * 0.80 - 3) * 5700000)

                -- FV 55+: 4+ WAR (star territory)
                ELSE
                    10600000 + 7200000 + (2 * 5700000) + ((ho.mean_peak_war * 0.80 - 4) * 5600000)
            END,
        0) as progressive_value,

        -- Compare to flat rate (old method)
        ROUND(ho.mean_peak_war * 0.80 * 8000000, 0) as flat_rate_value

    FROM historical_outcomes ho
    JOIN fangraphs_fv_ceilings fg ON ho.fv_tier = fg.fv_tier
),

-- Add pitcher discount (25% less value due to injury risk)
final_values AS (
    SELECT
        fv_tier,
        'BAT' as player_type,
        injury_adjusted_war,
        progressive_value as expected_value,
        flat_rate_value
    FROM war_progressive_values

    UNION ALL

    SELECT
        fv_tier,
        'PIT' as player_type,
        injury_adjusted_war,
        ROUND(progressive_value * 0.75, 0) as expected_value,  -- 25% pitcher discount
        ROUND(flat_rate_value * 0.75, 0) as flat_rate_value
    FROM war_progressive_values
)

SELECT
    fv_tier,
    player_type,
    injury_adjusted_war as expected_war,
    expected_value,
    flat_rate_value,
    ROUND(100.0 * (expected_value - flat_rate_value) / flat_rate_value, 1) || '%' as premium_vs_flat

FROM final_values
ORDER BY
    player_type DESC,
    CASE fv_tier
        WHEN '60+ Elite' THEN 1
        WHEN '55-60 High' THEN 2
        WHEN '50-55 Solid' THEN 3
        WHEN '45-50 Moderate' THEN 4
        WHEN '40-45 Fringe' THEN 5
        ELSE 6
    END
