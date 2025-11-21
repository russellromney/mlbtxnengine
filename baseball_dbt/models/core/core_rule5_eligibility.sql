-- Rule 5 Draft Eligibility (roster protection pressure)
--
-- Identifies prospects who must be added to 40-man roster or risk Rule 5 draft
-- Rule 5 eligibility based on signing age:
-- - Signed at 18 or younger: Eligible after 5 professional seasons
-- - Signed at 19+: Eligible after 4 professional seasons
--
-- Why this matters:
-- - Forces roster decisions: Add to 40-man (blocks other moves) or risk losing player
-- - Value signal: Teams protect prospects they believe in
-- - Trade leverage: Rule 5 pressure creates trade urgency (trade before lose for nothing)
-- - Organizational planning: 40-man roster space is finite (constraints matter)

{{ config(materialized='table') }}

WITH current_prospects AS (
    SELECT
        player_id,
        player_name,
        team_code,
        position,
        ranking_year,
        mlb_rank,
        fv,
        eta,
        risk,

        -- Assume signing age (rough proxy: current year - ETA + 18 for typical prospect age)
        -- This is a rough estimate since we don't have actual signing age data
        -- Conservative approach: assume signed at 18 (5-year rule applies)
        2025 - eta + 18 as estimated_current_age,
        18 as assumed_signing_age  -- Conservative assumption (most international = 16-18)

    FROM {{ ref('stg_prospects_unified') }}
    WHERE ranking_year = 2025  -- Current prospects only
),

rule5_status AS (
    SELECT
        player_id,
        player_name,
        team_code,
        position,
        mlb_rank,
        fv,
        eta,
        risk,
        estimated_current_age,
        assumed_signing_age,

        -- Professional seasons (estimate based on current age - signing age)
        -- Note: This is rough without actual signing year data
        CASE
            WHEN estimated_current_age >= assumed_signing_age
            THEN estimated_current_age - assumed_signing_age
            ELSE 0
        END as estimated_pro_seasons,

        -- Rule 5 eligibility threshold
        -- Signed at 18 or younger = 5 years, Signed at 19+ = 4 years
        CASE
            WHEN assumed_signing_age <= 18 THEN 5
            ELSE 4
        END as rule5_threshold_seasons

    FROM current_prospects
)

SELECT
    player_id,
    player_name,
    team_code,
    position,
    mlb_rank,
    fv,
    eta,
    risk,
    estimated_current_age,
    estimated_pro_seasons,
    rule5_threshold_seasons,

    -- Rule 5 eligibility status
    CASE
        WHEN estimated_pro_seasons >= rule5_threshold_seasons THEN 1
        ELSE 0
    END as is_rule5_eligible,

    -- Years until Rule 5 eligible (if not yet eligible)
    CASE
        WHEN estimated_pro_seasons < rule5_threshold_seasons
        THEN rule5_threshold_seasons - estimated_pro_seasons
        ELSE 0
    END as years_until_rule5_eligible,

    -- Rule 5 pressure tier (organizational urgency to protect)
    CASE
        -- Immediate pressure: Eligible now + high value
        WHEN estimated_pro_seasons >= rule5_threshold_seasons AND fv >= 50
        THEN 'must_protect_now'

        -- Eligible but borderline value (teams may risk it)
        WHEN estimated_pro_seasons >= rule5_threshold_seasons AND fv >= 45
        THEN 'eligible_borderline'

        -- Eligible but low value (unlikely to be protected)
        WHEN estimated_pro_seasons >= rule5_threshold_seasons
        THEN 'eligible_unlikely_protect'

        -- 1 year away + high value (plan ahead)
        WHEN (rule5_threshold_seasons - estimated_pro_seasons) = 1 AND fv >= 50
        THEN 'protect_next_year'

        -- 2+ years away (no immediate pressure)
        ELSE 'no_immediate_pressure'
    END as rule5_pressure_tier,

    -- Roster constraint signal
    -- High-value prospects create 40-man roster crunch
    CASE
        WHEN estimated_pro_seasons >= rule5_threshold_seasons AND fv >= 55
        THEN 'high_priority_protect'

        WHEN estimated_pro_seasons >= rule5_threshold_seasons AND fv >= 50
        THEN 'medium_priority_protect'

        WHEN (rule5_threshold_seasons - estimated_pro_seasons) = 1 AND fv >= 55
        THEN 'future_40man_crunch'

        ELSE 'no_40man_pressure'
    END as roster_constraint_signal,

    -- Trade urgency flag
    -- Teams may trade rather than lose to Rule 5 or create 40-man crunch
    CASE
        WHEN estimated_pro_seasons >= rule5_threshold_seasons
             AND fv >= 45
             AND fv < 55  -- Borderline prospects = trade candidates
        THEN 1
        ELSE 0
    END as rule5_trade_urgency,

    -- Component-based Rule 5 value adjustment
    -- Captures: 40-man roster opportunity cost, trade urgency premium, organizational constraints
    -- Must protect now = negative (roster crunch), Trade urgency = positive (seller desperation)
    CASE
        -- Must protect now (high value): -$2-3M roster crunch cost
        -- 40-man spot has opportunity cost (blocks other moves, DFA risk)
        WHEN estimated_pro_seasons >= rule5_threshold_seasons AND fv >= 55 THEN
            -2500000.0  -- $2.5M roster constraint penalty

        -- Must protect (medium value): -$1-2M roster crunch
        WHEN estimated_pro_seasons >= rule5_threshold_seasons AND fv >= 50 THEN
            -1500000.0  -- $1.5M roster constraint penalty

        -- Trade urgency (borderline): +$1-2M seller desperation premium
        -- Teams may overpay to avoid losing for nothing in Rule 5
        WHEN estimated_pro_seasons >= rule5_threshold_seasons
             AND fv >= 45
             AND fv < 55 THEN
            1500000.0  -- $1.5M trade urgency premium

        -- Eligible but unlikely to protect: No impact
        WHEN estimated_pro_seasons >= rule5_threshold_seasons THEN
            0.0

        -- Not yet eligible: No impact
        ELSE 0.0
    END as rule5_value_component

FROM rule5_status
ORDER BY
    CASE WHEN is_rule5_eligible = 1 THEN 0 ELSE 1 END,  -- Eligible first
    fv DESC,  -- High FV first
    years_until_rule5_eligible ASC  -- Soonest eligible first
