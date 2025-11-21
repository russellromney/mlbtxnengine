-- Pitcher stuff trends (K/9 as proxy for velocity/stuff quality)
--
-- Tracks year-over-year changes in K/9 to identify declining stuff
-- K/9 decline often signals velocity loss, injury risk, or aging
--
-- Velocity data not available, so using K/9 as best available proxy:
-- - Strong correlation: Higher velo → more whiffs → more strikeouts
-- - Observable signal: Sudden K/9 drops indicate stuff decline
-- - Actionable: Declining K/9 = sell signal, rising K/9 = buy signal
--
-- Key approach:
-- - 3-year window (2022-2024) for trend analysis
-- - Year-over-year K/9 changes (absolute and percentage)
-- - Multi-year trend classification (improving, stable, declining)
-- - Flag concerning declines (injury/aging red flags)
--
-- Why this matters:
-- - Predictive signal: K/9 decline precedes performance collapse
-- - Injury risk: Sudden drops often indicate hidden injury
-- - Aging curve: Gradual decline expected, but sharp drops = sell urgency
-- - Buy-low opportunities: Temporary dips with stable peripherals

{{ config(materialized='table') }}

WITH recent_pitching AS (
    SELECT
        player_id,
        player_name,
        season,
        team,
        ip,
        k_per_9,
        bb_per_9,
        war,
        age

    FROM raw_historical_pitching
    WHERE season >= 2022  -- 3-year window (2022-2024)
      AND season <= 2024
      AND ip >= 30  -- Minimum innings per season (includes part-time/injured)
),

year_over_year_changes AS (
    SELECT
        curr.player_id,
        curr.player_name,
        curr.season,
        curr.team,
        curr.age,
        curr.ip as curr_ip,
        curr.k_per_9 as curr_k9,
        curr.bb_per_9 as curr_bb9,
        curr.war as curr_war,

        -- Previous year data (for YoY comparison)
        prev.season as prev_season,
        prev.ip as prev_ip,
        prev.k_per_9 as prev_k9,
        prev.bb_per_9 as prev_bb9,
        prev.war as prev_war,

        -- K/9 change (absolute)
        curr.k_per_9 - prev.k_per_9 as k9_change_abs,

        -- K/9 change (percentage)
        CASE
            WHEN prev.k_per_9 > 0 THEN
                ((curr.k_per_9 - prev.k_per_9) / prev.k_per_9)
            ELSE NULL
        END as k9_change_pct,

        -- WAR change (context for performance)
        curr.war - prev.war as war_change

    FROM recent_pitching curr
    LEFT JOIN recent_pitching prev
        ON curr.player_id = prev.player_id
        AND prev.season = curr.season - 1  -- Previous year
        AND prev.ip >= 30  -- Must have pitched previous year
),

-- Calculate multi-year trends (for each pitcher's most recent season)
multi_year_trends AS (
    SELECT
        player_id,
        player_name,

        -- Most recent season metrics
        MAX(season) as most_recent_season,
        MAX(CASE WHEN season = (SELECT MAX(season) FROM year_over_year_changes WHERE player_id = yoy.player_id)
            THEN team END) as most_recent_team,
        MAX(CASE WHEN season = (SELECT MAX(season) FROM year_over_year_changes WHERE player_id = yoy.player_id)
            THEN age END) as current_age,

        -- Current K/9 and IP
        MAX(CASE WHEN season = (SELECT MAX(season) FROM year_over_year_changes WHERE player_id = yoy.player_id)
            THEN curr_k9 END) as current_k9,
        MAX(CASE WHEN season = (SELECT MAX(season) FROM year_over_year_changes WHERE player_id = yoy.player_id)
            THEN curr_ip END) as current_ip,

        -- Average K/9 change over available years
        AVG(k9_change_abs) as avg_k9_change_3yr,

        -- Total K/9 change (first to last available season)
        MAX(CASE WHEN season = (SELECT MAX(season) FROM year_over_year_changes WHERE player_id = yoy.player_id)
            THEN curr_k9 END) -
        MIN(CASE WHEN season = (SELECT MIN(season) FROM year_over_year_changes WHERE player_id = yoy.player_id)
            THEN curr_k9 END) as total_k9_change,

        -- Most recent YoY change
        MAX(CASE WHEN season = (SELECT MAX(season) FROM year_over_year_changes WHERE player_id = yoy.player_id)
            THEN k9_change_abs END) as latest_k9_change,

        MAX(CASE WHEN season = (SELECT MAX(season) FROM year_over_year_changes WHERE player_id = yoy.player_id)
            THEN k9_change_pct END) as latest_k9_change_pct,

        -- Years with valid YoY comparisons
        COUNT(CASE WHEN k9_change_abs IS NOT NULL THEN 1 END) as years_with_comparisons,

        -- Average WAR (for context)
        AVG(curr_war) as avg_war_3yr

    FROM year_over_year_changes yoy
    GROUP BY player_id, player_name
    HAVING years_with_comparisons >= 1  -- Must have at least 1 YoY comparison
),

-- Create final metrics with proper aliases
final_metrics AS (
    SELECT
        player_id,
        player_name,
        most_recent_team,
        most_recent_season,
        current_age,

        -- Current metrics
        ROUND(current_k9, 2) as current_k9,
        ROUND(current_ip, 1) as current_ip,

        -- Trend metrics
        ROUND(latest_k9_change, 2) as latest_k9_change,
        ROUND(latest_k9_change_pct, 3) as latest_k9_change_pct,
        ROUND(avg_k9_change_3yr, 2) as avg_k9_change_3yr,
        ROUND(total_k9_change, 2) as total_k9_change_3yr,

        years_with_comparisons,
        ROUND(avg_war_3yr, 1) as avg_war_3yr

    FROM multi_year_trends
    WHERE current_k9 IS NOT NULL  -- Must have current K/9 data
)

SELECT
    player_id,
    player_name,
    most_recent_team,
    most_recent_season,
    current_age,
    current_k9,
    current_ip,
    latest_k9_change,
    latest_k9_change_pct,
    avg_k9_change_3yr,
    total_k9_change_3yr,
    years_with_comparisons,
    avg_war_3yr,

    -- Trend classification
    CASE
        -- Improving: Consistent gains in K/9
        WHEN total_k9_change_3yr >= 1.0 AND avg_k9_change_3yr > 0 THEN 'improving_stuff'

        -- Stable: Small fluctuations
        WHEN total_k9_change_3yr BETWEEN -0.5 AND 0.5 THEN 'stable_stuff'

        -- Gradual decline: Expected aging (not alarming)
        WHEN total_k9_change_3yr >= -1.5 AND total_k9_change_3yr < -0.5 THEN 'gradual_decline'

        -- Concerning decline: Faster than normal aging
        WHEN total_k9_change_3yr >= -2.5 AND total_k9_change_3yr < -1.5 THEN 'concerning_decline'

        -- Sharp decline: Major red flag (injury/collapse)
        WHEN total_k9_change_3yr < -2.5 THEN 'sharp_decline'

        ELSE 'insufficient_data'
    END as stuff_trend,

    -- Injury/decline risk flag
    -- Sudden drops (15%+ in single year) = red flag
    CASE
        WHEN latest_k9_change_pct IS NOT NULL AND latest_k9_change_pct <= -0.15 THEN 'high_risk'
        WHEN total_k9_change_3yr < -1.5 THEN 'elevated_risk'
        WHEN total_k9_change_3yr < -0.5 AND current_age >= 32 THEN 'aging_risk'
        ELSE 'low_risk'
    END as decline_risk,

    -- Trade signal (buy/sell/hold)
    CASE
        -- Buy signal: Improving stuff, especially young pitchers
        WHEN total_k9_change_3yr >= 1.0 AND current_age < 28 THEN 'strong_buy'
        WHEN total_k9_change_3yr >= 0.5 THEN 'buy'

        -- Sell signal: Declining stuff, especially with age
        WHEN latest_k9_change_pct <= -0.15 THEN 'strong_sell'  -- 15%+ drop in 1 year
        WHEN total_k9_change_3yr < -1.5 AND current_age >= 30 THEN 'sell'

        -- Hold: Stable or unclear
        ELSE 'hold'
    END as trade_signal,

    -- Age-adjusted expectation
    -- Older pitchers expected to decline, so less alarming
    CASE
        WHEN current_age < 27 THEN 'early_career'
        WHEN current_age < 30 THEN 'prime'
        WHEN current_age < 33 THEN 'late_prime'
        WHEN current_age < 36 THEN 'decline_phase'
        ELSE 'late_career'
    END as age_phase,

    -- Component-based stuff trends value adjustment
    -- Captures: injury risk premium/penalty, aging curve signals, sell urgency, buy-low opportunities
    -- Improving stuff = positive (upside potential), Sharp decline = negative (injury/collapse risk)
    CASE
        -- Improving stuff (young pitchers): +$2-3M upside premium
        WHEN total_k9_change_3yr >= 1.0 AND current_age < 28 THEN
            (2.0 + (total_k9_change_3yr - 1.0) * 0.5) * 1000000

        -- Improving stuff (prime age): +$1-2M
        WHEN total_k9_change_3yr >= 1.0 THEN
            (1.0 + (total_k9_change_3yr - 1.0) * 0.3) * 1000000

        -- Gradual gains: +$0.5-1M
        WHEN total_k9_change_3yr >= 0.5 THEN
            (0.5 + (total_k9_change_3yr - 0.5) * 0.5) * 1000000

        -- Stable: $0 (no adjustment)
        WHEN total_k9_change_3yr BETWEEN -0.5 AND 0.5 THEN
            0.0

        -- Gradual decline (expected aging): -$0.5M to -$1M
        WHEN total_k9_change_3yr >= -1.5 AND total_k9_change_3yr < -0.5 THEN
            (total_k9_change_3yr + 0.5) * 500000

        -- Concerning decline: -$1M to -$2M
        WHEN total_k9_change_3yr >= -2.5 AND total_k9_change_3yr < -1.5 THEN
            (total_k9_change_3yr + 1.5) * 1000000 - 1000000

        -- Sharp decline (injury/collapse): -$2M to -$4M
        WHEN total_k9_change_3yr < -2.5 THEN
            (total_k9_change_3yr + 2.5) * 600000 - 2000000

        ELSE 0.0
    END as stuff_trends_value_component

FROM final_metrics
ORDER BY
    CASE
        WHEN (CASE
            WHEN total_k9_change_3yr >= 1.0 AND avg_k9_change_3yr > 0 THEN 'improving_stuff'
            WHEN total_k9_change_3yr BETWEEN -0.5 AND 0.5 THEN 'stable_stuff'
            WHEN total_k9_change_3yr >= -1.5 AND total_k9_change_3yr < -0.5 THEN 'gradual_decline'
            WHEN total_k9_change_3yr >= -2.5 AND total_k9_change_3yr < -1.5 THEN 'concerning_decline'
            WHEN total_k9_change_3yr < -2.5 THEN 'sharp_decline'
            ELSE 'insufficient_data'
        END) = 'sharp_decline' THEN 1
        WHEN (CASE
            WHEN total_k9_change_3yr >= 1.0 AND avg_k9_change_3yr > 0 THEN 'improving_stuff'
            WHEN total_k9_change_3yr BETWEEN -0.5 AND 0.5 THEN 'stable_stuff'
            WHEN total_k9_change_3yr >= -1.5 AND total_k9_change_3yr < -0.5 THEN 'gradual_decline'
            WHEN total_k9_change_3yr >= -2.5 AND total_k9_change_3yr < -1.5 THEN 'concerning_decline'
            WHEN total_k9_change_3yr < -2.5 THEN 'sharp_decline'
            ELSE 'insufficient_data'
        END) = 'concerning_decline' THEN 2
        WHEN (CASE
            WHEN total_k9_change_3yr >= 1.0 AND avg_k9_change_3yr > 0 THEN 'improving_stuff'
            WHEN total_k9_change_3yr BETWEEN -0.5 AND 0.5 THEN 'stable_stuff'
            WHEN total_k9_change_3yr >= -1.5 AND total_k9_change_3yr < -0.5 THEN 'gradual_decline'
            WHEN total_k9_change_3yr >= -2.5 AND total_k9_change_3yr < -1.5 THEN 'concerning_decline'
            WHEN total_k9_change_3yr < -2.5 THEN 'sharp_decline'
            ELSE 'insufficient_data'
        END) = 'improving_stuff' THEN 3
        ELSE 4
    END,
    total_k9_change_3yr ASC  -- Biggest declines first
