-- Non-linear prospect valuations using actual $/WAR curve from contracts
-- Stars get better value per WAR than role players
{{ config(materialized='table') }}

WITH fangraphs_fv_ceilings AS (
    -- FanGraphs' FV-to-WAR ceiling mappings
    SELECT '60+ Elite' as fv_tier, 5.0 as fg_ceiling_war
    UNION ALL SELECT '55-60 High', 4.0
    UNION ALL SELECT '50-55 Solid', 3.0
    UNION ALL SELECT '45-50 Moderate', 2.0
    UNION ALL SELECT '40-45 Fringe', 1.0
),

historical_outcomes AS (
    -- Get probability distribution from our historical analysis
    SELECT
        fv_tier,
        total_prospects,

        -- Parse percentages and convert to probabilities
        CAST(REPLACE(pct_became_star, '%', '') AS REAL) / 100.0 as p_star,
        (CAST(REPLACE(pct_became_impact, '%', '') AS REAL) - CAST(REPLACE(pct_became_star, '%', '') AS REAL)) / 100.0 as p_impact,
        (CAST(REPLACE(pct_became_regular, '%', '') AS REAL) - CAST(REPLACE(pct_became_impact, '%', '') AS REAL)) / 100.0 as p_regular,

        -- WAR percentiles
        max_peak_war,
        p90_peak_war,
        p75_peak_war,
        median_peak_war,
        mean_peak_war

    FROM {{ ref('analysis_prospect_outcomes_v2') }}
),

-- $/WAR rates by tier (from actual contracts)
dollar_per_war_rates AS (
    SELECT '5+ WAR' as tier, 5600000 as rate
    UNION ALL SELECT '3-5 WAR', 5700000
    UNION ALL SELECT '2-3 WAR', 7200000
    UNION ALL SELECT '1-2 WAR', 10600000
    UNION ALL SELECT '0-1 WAR', 32000000
),

bayesian_war_estimates AS (
    SELECT
        ho.fv_tier,
        ho.total_prospects,
        fg.fg_ceiling_war,

        -- Probability distribution (conditional on becoming 2+ WAR regular)
        (ho.p_star + ho.p_impact + ho.p_regular) as p_becomes_regular,
        ho.p_star / (ho.p_star + ho.p_impact + ho.p_regular) as p_star_adjusted,
        ho.p_impact / (ho.p_star + ho.p_impact + ho.p_regular) as p_impact_adjusted,
        ho.p_regular / (ho.p_star + ho.p_impact + ho.p_regular) as p_regular_adjusted,

        -- Bayesian expected WAR (conditional on making it)
        ROUND(
            (ho.p_star / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.max_peak_war, fg.fg_ceiling_war)) +
            (ho.p_impact / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.p90_peak_war, fg.fg_ceiling_war * 0.75)) +
            (ho.p_regular / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.p75_peak_war, fg.fg_ceiling_war * 0.50)),
        2) as bayesian_war,

        -- Apply injury discount (20%)
        ROUND(
            0.80 * (
                (ho.p_star / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.max_peak_war, fg.fg_ceiling_war)) +
                (ho.p_impact / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.p90_peak_war, fg.fg_ceiling_war * 0.75)) +
                (ho.p_regular / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.p75_peak_war, fg.fg_ceiling_war * 0.50))
            ),
        2) as injury_adjusted_war

    FROM historical_outcomes ho
    JOIN fangraphs_fv_ceilings fg ON ho.fv_tier = fg.fv_tier
),

-- Convert WAR to dollars using non-linear curve
prospect_values AS (
    SELECT
        *,
        -- Map WAR to appropriate $/WAR rate
        CASE
            WHEN injury_adjusted_war >= 5 THEN 5600000
            WHEN injury_adjusted_war >= 3 THEN 5700000
            WHEN injury_adjusted_war >= 2 THEN 7200000
            WHEN injury_adjusted_war >= 1 THEN 10600000
            ELSE 32000000
        END as dollars_per_war_rate,

        -- Calculate dollar value with non-linear rate
        ROUND(
            injury_adjusted_war * CASE
                WHEN injury_adjusted_war >= 5 THEN 5600000
                WHEN injury_adjusted_war >= 3 THEN 5700000
                WHEN injury_adjusted_war >= 2 THEN 7200000
                WHEN injury_adjusted_war >= 1 THEN 10600000
                ELSE 32000000
            END,
        0) as expected_value_nonlinear,

        -- Compare to linear $8M/WAR
        ROUND(injury_adjusted_war * 8000000, 0) as expected_value_linear

    FROM bayesian_war_estimates
)

SELECT
    fv_tier,
    total_prospects,
    ROUND(p_becomes_regular * 100, 1) || '%' as prob_becomes_regular,

    -- WAR estimates
    fg_ceiling_war,
    bayesian_war,
    injury_adjusted_war as final_war,

    -- Dollar values (non-linear)
    dollars_per_war_rate,
    expected_value_nonlinear as expected_value,
    expected_value_linear,

    -- Comparison
    ROUND(100.0 * (expected_value_nonlinear - expected_value_linear) / expected_value_linear, 1) || '%' as diff_vs_linear

FROM prospect_values
ORDER BY
    CASE fv_tier
        WHEN '60+ Elite' THEN 1
        WHEN '55-60 High' THEN 2
        WHEN '50-55 Solid' THEN 3
        WHEN '45-50 Moderate' THEN 4
        ELSE 5
    END
