-- Contact quality analysis and leading indicators
--
-- Uses Statcast metrics (exit velocity, barrel rate, hard-hit rate) to identify:
-- - Buy-low candidates: Strong contact quality, underperforming results
-- - Sell-high candidates: Weak contact quality, overperforming results
-- - Regression candidates: Large gaps between contact quality and performance

{{ config(materialized='table') }}

WITH contact_metrics AS (
    SELECT
        player_id,
        mlbamid,
        player_name,
        teamid,
        team_code,
        depth_chart_position,
        age,

        -- Actual Performance
        actual_war,
        actual_wrc_plus,
        actual_avg,
        actual_pa,

        -- Contact Quality (Statcast)
        actual_exit_velocity,
        actual_barrel_pct,
        actual_hardhit_pct,
        actual_batted_ball_events,

        -- 2025 Projections
        proj_war,
        proj_wrc_plus,
        proj_avg,

        season

    FROM {{ ref('stg_fg_rosters') }}
    WHERE actual_batted_ball_events >= 100  -- Minimum sample size
),

-- Calculate contact quality percentiles
contact_percentiles AS (
    SELECT
        *,
        -- Percentile rank within league
        PERCENT_RANK() OVER (ORDER BY actual_exit_velocity) as ev_percentile,
        PERCENT_RANK() OVER (ORDER BY actual_barrel_pct) as barrel_percentile,
        PERCENT_RANK() OVER (ORDER BY actual_hardhit_pct) as hardhit_percentile,
        PERCENT_RANK() OVER (ORDER BY actual_wrc_plus) as wrc_plus_percentile

    FROM contact_metrics
),

-- Calculate composite contact quality score
contact_scores AS (
    SELECT
        *,

        -- Composite contact quality score (0-100 scale)
        -- Weight: EV (40%), Barrel% (35%), HardHit% (25%)
        (
            COALESCE(ev_percentile, 0.5) * 40.0 +
            COALESCE(barrel_percentile, 0.5) * 35.0 +
            COALESCE(hardhit_percentile, 0.5) * 25.0
        ) as contact_quality_score,

        -- Performance vs contact quality gap
        (
            COALESCE(wrc_plus_percentile, 0.5) -
            (
                COALESCE(ev_percentile, 0.5) * 0.4 +
                COALESCE(barrel_percentile, 0.5) * 0.35 +
                COALESCE(hardhit_percentile, 0.5) * 0.25
            )
        ) * 100.0 as performance_contact_gap

    FROM contact_percentiles
),

-- Identify buy-low and sell-high candidates
opportunity_flags AS (
    SELECT
        *,

        -- Contact quality tiers
        CASE
            WHEN contact_quality_score >= 75 THEN 'elite'
            WHEN contact_quality_score >= 60 THEN 'above_average'
            WHEN contact_quality_score >= 40 THEN 'average'
            WHEN contact_quality_score >= 25 THEN 'below_average'
            ELSE 'poor'
        END as contact_quality_tier,

        -- BUY-LOW CANDIDATE: Strong contact, weak results
        -- Good exit velo + barrel rate, but low wRC+ (unlucky/poor BA)
        CASE
            WHEN actual_exit_velocity >= 90.0
             AND actual_barrel_pct >= 0.10
             AND actual_wrc_plus < 100
             AND age < 30
            THEN 1
            ELSE 0
        END as is_buy_low_candidate,

        -- SELL-HIGH CANDIDATE: Weak contact, strong results
        -- Low exit velo + barrel rate, but high wRC+ (lucky/high BABIP)
        CASE
            WHEN actual_exit_velocity < 88.0
             AND actual_barrel_pct < 0.08
             AND actual_wrc_plus > 115
            THEN 1
            ELSE 0
        END as is_sell_high_candidate,

        -- BREAKOUT CANDIDATE: Good contact + improving + young
        CASE
            WHEN contact_quality_score >= 60
             AND age < 27
             AND proj_wrc_plus > actual_wrc_plus + 10
            THEN 1
            ELSE 0
        END as is_breakout_candidate,

        -- REGRESSION CANDIDATE: Performance much better than contact quality suggests
        CASE
            WHEN performance_contact_gap > 15  -- Results 15+ percentile points above contact
             AND actual_wrc_plus > 100
            THEN 1
            ELSE 0
        END as is_regression_candidate,

        -- STRONG UNDERLYING METRICS: Elite contact regardless of results
        CASE
            WHEN actual_exit_velocity >= 91.0
             AND actual_barrel_pct >= 0.12
            THEN 1
            ELSE 0
        END as has_elite_contact,

        -- WEAK UNDERLYING METRICS: Poor contact despite any success
        CASE
            WHEN actual_exit_velocity < 87.0
             AND actual_hardhit_pct < 0.35
            THEN 1
            ELSE 0
        END as has_poor_contact

    FROM contact_scores
),

-- Calculate expected vs actual performance
expected_performance AS (
    SELECT
        *,

        -- Simplified xwOBA estimation based on contact quality
        -- Better contact → higher expected wOBA
        -- Rule of thumb: .320 average, adjust by contact quality
        0.320 + (contact_quality_score - 50) * 0.002 as estimated_xwoba,

        -- Expected wRC+ based on contact quality
        -- Scale contact_quality_score (0-100) to wRC+ range
        70 + (contact_quality_score * 0.6) as estimated_wrc_plus

    FROM opportunity_flags
),

final AS (
    SELECT
        *,

        -- Gap between actual and expected performance
        actual_wrc_plus - estimated_wrc_plus as wrc_plus_vs_expected,

        -- Buy-low value: How much upside if contact quality translates to results?
        CASE
            WHEN is_buy_low_candidate = 1 THEN
                (estimated_wrc_plus - actual_wrc_plus) / 10.0  -- Rough WAR estimate
            ELSE 0.0
        END as buy_low_upside_war,

        -- Sell-high risk: How much downside if regression occurs?
        CASE
            WHEN is_sell_high_candidate = 1 THEN
                (actual_wrc_plus - estimated_wrc_plus) / 10.0  -- Rough WAR estimate
            ELSE 0.0
        END as sell_high_risk_war

    FROM expected_performance
)

SELECT
    -- Identifiers
    player_id,
    mlbamid,
    player_name,
    teamid,
    team_code,
    depth_chart_position,
    age,

    -- Actual Performance
    actual_war,
    actual_wrc_plus,
    actual_avg,
    actual_pa,

    -- Contact Quality Metrics
    actual_exit_velocity,
    actual_barrel_pct,
    actual_hardhit_pct,
    actual_batted_ball_events,

    -- Contact Quality Scores
    contact_quality_score,
    contact_quality_tier,
    ev_percentile,
    barrel_percentile,
    hardhit_percentile,

    -- Performance Gaps
    performance_contact_gap,
    wrc_plus_vs_expected,

    -- Opportunity Flags
    is_buy_low_candidate,
    is_sell_high_candidate,
    is_breakout_candidate,
    is_regression_candidate,
    has_elite_contact,
    has_poor_contact,

    -- Expected Performance
    estimated_xwoba,
    estimated_wrc_plus,

    -- Upside/Risk Estimates
    buy_low_upside_war,
    sell_high_risk_war,

    -- Projections
    proj_war,
    proj_wrc_plus,

    -- Metadata
    season

FROM final

ORDER BY buy_low_upside_war DESC, contact_quality_score DESC
