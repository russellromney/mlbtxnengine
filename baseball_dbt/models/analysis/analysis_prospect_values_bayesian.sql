-- Bayesian prospect valuation: FanGraphs FV ceilings weighted by historical outcome probabilities
-- Discounted for injury risk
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
        -- pct_became_X is cumulative (includes all better outcomes)
        CAST(REPLACE(pct_became_star, '%', '') AS REAL) / 100.0 as p_star_raw,           -- 5+ WAR
        CAST(REPLACE(pct_became_impact, '%', '') AS REAL) / 100.0 as p_impact_raw,  -- 3+ WAR (includes stars)
        CAST(REPLACE(pct_became_regular, '%', '') AS REAL) / 100.0 as p_regular_raw,  -- 2+ WAR (includes impact and stars)

        -- Calculate incremental probabilities
        CAST(REPLACE(pct_became_star, '%', '') AS REAL) / 100.0 as p_star,
        (CAST(REPLACE(pct_became_impact, '%', '') AS REAL) - CAST(REPLACE(pct_became_star, '%', '') AS REAL)) / 100.0 as p_impact,
        (CAST(REPLACE(pct_became_regular, '%', '') AS REAL) - CAST(REPLACE(pct_became_impact, '%', '') AS REAL)) / 100.0 as p_regular,

        -- For simplicity: cut off anyone who doesn't hit 2+ WAR
        -- So p_contributor = 0, we only value players who become 2+ WAR regulars
        0.0 as p_contributor,
        (100.0 - CAST(REPLACE(pct_became_regular, '%', '') AS REAL)) / 100.0 as p_bust,

        -- Actual WAR percentiles for each tier
        max_peak_war,
        p90_peak_war,
        p75_peak_war,
        median_peak_war,
        mean_peak_war

    FROM {{ ref('analysis_prospect_outcomes_v2') }}
),

bayesian_expected_values AS (
    SELECT
        ho.fv_tier,
        ho.total_prospects,
        fg.fg_ceiling_war,

        -- Probability distribution (original)
        ROUND(ho.p_star, 3) as p_star,
        ROUND(ho.p_impact, 3) as p_impact,
        ROUND(ho.p_regular, 3) as p_regular,
        ROUND(ho.p_contributor, 3) as p_contributor,
        ROUND(ho.p_bust, 3) as p_bust,

        -- Cut off bottom ~60-70% (anyone who doesn't hit 2+ WAR)
        -- Conditional on becoming a 2+ WAR regular
        (ho.p_star + ho.p_impact + ho.p_regular) as p_becomes_regular,

        ROUND(ho.p_star / (ho.p_star + ho.p_impact + ho.p_regular), 3) as p_star_adjusted,
        ROUND(ho.p_impact / (ho.p_star + ho.p_impact + ho.p_regular), 3) as p_impact_adjusted,
        ROUND(ho.p_regular / (ho.p_star + ho.p_impact + ho.p_regular), 3) as p_regular_adjusted,

        -- Bayesian expected WAR: weight FG ceiling by outcome probabilities
        -- Conditional on player becoming a 2+ WAR regular (cutting off busts and marginal contributors)
        ROUND(
            (ho.p_star / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.max_peak_war, fg.fg_ceiling_war)) +  -- Stars hit close to ceiling
            (ho.p_impact / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.p90_peak_war, fg.fg_ceiling_war * 0.75)) +  -- Impact players hit 75% of ceiling
            (ho.p_regular / (ho.p_star + ho.p_impact + ho.p_regular) * COALESCE(ho.p75_peak_war, fg.fg_ceiling_war * 0.50)),  -- Regulars hit 50% of ceiling
        2) as bayesian_expected_war,

        -- Compare to other methods
        ROUND(ho.mean_peak_war, 2) as historical_mean_war,
        ROUND(fg.fg_ceiling_war, 2) as fangraphs_ceiling_war

    FROM historical_outcomes ho
    JOIN fangraphs_fv_ceilings fg ON ho.fv_tier = fg.fv_tier
),

injury_adjusted AS (
    SELECT
        *,

        -- Injury risk discount (15% for position players, 25% for pitchers)
        -- Using average of 20% across all prospects
        ROUND(bayesian_expected_war * 0.80, 2) as injury_adjusted_war,

        -- Convert to dollar value ($8M per WAR)
        ROUND(bayesian_expected_war * 0.80 * 8000000, 0) as expected_value,

        -- Also show pre-injury discount
        ROUND(bayesian_expected_war * 8000000, 0) as pre_injury_value

    FROM bayesian_expected_values
)

SELECT
    fv_tier,
    total_prospects,

    -- Original probability distribution
    ROUND(p_becomes_regular * 100, 1) || '%' as prob_becomes_regular,
    ROUND(p_star * 100, 1) || '%' as prob_star_original,
    ROUND(p_impact * 100, 1) || '%' as prob_impact_original,

    -- Adjusted probabilities (conditional on becoming 2+ WAR regular)
    ROUND(p_star_adjusted * 100, 1) || '%' as prob_star_conditional,
    ROUND(p_impact_adjusted * 100, 1) || '%' as prob_impact_conditional,
    ROUND(p_regular_adjusted * 100, 1) || '%' as prob_regular_conditional,

    -- WAR expectations
    fangraphs_ceiling_war as fg_ceiling,
    bayesian_expected_war as bayesian_war,
    injury_adjusted_war as final_war,
    historical_mean_war as old_mean_war,

    -- Dollar values
    expected_value,
    pre_injury_value,
    ROUND(historical_mean_war * 8000000, 0) as old_mean_value,

    -- Comparison
    ROUND(100.0 * (injury_adjusted_war - fangraphs_ceiling_war) / fangraphs_ceiling_war, 1) || '%' as diff_from_fg

FROM injury_adjusted
ORDER BY
    CASE fv_tier
        WHEN '60+ Elite' THEN 1
        WHEN '55-60 High' THEN 2
        WHEN '50-55 Solid' THEN 3
        WHEN '45-50 Moderate' THEN 4
        ELSE 5
    END
