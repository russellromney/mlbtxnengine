-- Prospect blocking (MLB-ready prospects competing for same position/playing time)
--
-- TRUE blocking = MLB-ready prospects who need everyday at-bats competing for same spot
-- Not just "multiple prospects in system" - that's depth, not blocking
--
-- Key criteria for real blocking:
-- - MLB-ready (ETA 2025-2026, not distant futures)
-- - Quality threshold (FV 50+, not quad-A)
-- - Position players primarily (relievers = depth, SPs can block but less urgent)
-- - Multiple at same position arriving in same window
--
-- NOT blocking:
-- - Relief pitchers (teams value bullpen depth)
-- - Distant ETAs (2028+ = insurance, not blocking)
-- - Low FV (quad-A guys shuffle on/off roster)
-- - Prospects 3+ years away from MLB (not competing for same job yet)
--
-- Why this matters:
-- - Playing time scarcity: Can't give 3 prospects 600 PA at same position
-- - Development needs: Top prospects need everyday reps, not platoons
-- - 40-man pressure: MLB-ready prospects must be protected
-- - Trade urgency: "One has to go" creates sellers market

{{ config(materialized='table') }}

WITH current_prospects AS (
    SELECT
        player_id,
        player_name,
        team_code,
        position,
        mlb_rank,
        fv,
        eta,
        risk,
        ranking_year
    FROM {{ ref('stg_prospects_unified') }}
    WHERE ranking_year = 2025  -- Current year prospects
      AND fv >= 50  -- Quality prospects (50+ FV, not quad-A)
      AND eta <= 2026  -- MLB-ready soon (not distant insurance)
),

-- Filter to positions where blocking actually matters
blocking_eligible_prospects AS (
    SELECT
        *,
        -- Position type (relievers don't block)
        CASE
            WHEN position = 'RP' THEN 0  -- Relief pitchers = depth, not blocking
            WHEN position IN ('SP', 'C', '1B', '2B', '3B', 'SS', 'LF', 'CF', 'RF', 'DH') THEN 1
            ELSE 0
        END as position_blocks
    FROM current_prospects
    WHERE position != 'RP'  -- Exclude relief pitchers entirely
),

position_depth AS (
    -- Count MLB-ready prospects by team + position (excluding RPs)
    SELECT
        team_code,
        position,

        COUNT(*) as total_prospects,
        COUNT(CASE WHEN fv >= 60 THEN 1 END) as elite_prospects,
        COUNT(CASE WHEN fv >= 55 THEN 1 END) as plus_prospects,

        -- Immediate arrivals (2025)
        COUNT(CASE WHEN eta = 2025 THEN 1 END) as prospects_arriving_2025,

        -- Best prospect at this position (highest FV)
        MAX(fv) as max_fv_at_position,
        MIN(eta) as earliest_eta_at_position,

        -- Position blocking severity
        -- SPs can block but less urgent (rotation depth valued)
        -- Position players block hard (only one everyday starter)
        CASE
            WHEN position = 'SP' THEN 'rotation_depth'
            ELSE 'everyday_playing_time'
        END as blocking_type

    FROM blocking_eligible_prospects
    GROUP BY team_code, position
    HAVING total_prospects >= 2  -- Must have at least 2 prospects (blocking scenario)
),

blocking_scenarios AS (
    SELECT
        p.player_id,
        p.player_name,
        p.team_code,
        p.position,
        p.mlb_rank,
        p.fv,
        p.eta,
        p.risk,

        -- Position depth context
        pd.total_prospects as prospects_at_position,
        pd.elite_prospects,
        pd.plus_prospects,
        pd.prospects_arriving_2025,
        pd.max_fv_at_position,
        pd.blocking_type,

        -- Is this prospect blocked?
        -- Blocked = not the best prospect at this position
        CASE
            WHEN p.fv < pd.max_fv_at_position THEN 1
            ELSE 0
        END as is_blocked,

        -- Blocking severity (how many prospects ahead?)
        -- Count prospects at same position with higher FV (only blocking-eligible)
        (SELECT COUNT(*)
         FROM blocking_eligible_prospects p2
         WHERE p2.team_code = p.team_code
           AND p2.position = p.position
           AND p2.fv > p.fv) as prospects_ahead,

        -- ETA overlap (arriving in same window as better prospect?)
        CASE
            WHEN ABS(p.eta - pd.earliest_eta_at_position) <= 1 THEN 1
            ELSE 0
        END as eta_overlap

    FROM blocking_eligible_prospects p
    INNER JOIN position_depth pd
        ON p.team_code = pd.team_code
        AND p.position = pd.position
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
    prospects_at_position,
    elite_prospects,
    plus_prospects,
    prospects_arriving_2025,
    max_fv_at_position,
    blocking_type,
    is_blocked,
    prospects_ahead,
    eta_overlap,

    -- Blocking severity tier
    CASE
        -- Severe block: 2+ prospects ahead, ETA overlap
        WHEN prospects_ahead >= 2 AND eta_overlap = 1 THEN 'severe_block'

        -- Moderate block: 1 prospect ahead, ETA overlap
        WHEN prospects_ahead >= 1 AND eta_overlap = 1 THEN 'moderate_block'

        -- Mild block: Prospects ahead but different ETA windows
        WHEN prospects_ahead >= 1 AND eta_overlap = 0 THEN 'mild_block'

        -- Top prospect at position (not blocked)
        WHEN prospects_ahead = 0 THEN 'top_prospect_at_position'

        ELSE 'no_block'
    END as blocking_tier,

    -- Trade candidate flag
    -- Blocked MLB-ready prospects with FV 50-60 are prime trade candidates
    -- (Good enough to play, but blocked by someone better)
    -- Note: Elite prospects (60+) also tradeable but for different reasons (return value)
    CASE
        WHEN is_blocked = 1
             AND fv >= 50
             AND eta <= 2026  -- Must be MLB-ready
        THEN 1
        ELSE 0
    END as trade_candidate,

    -- Trade urgency score (0-100)
    -- Higher = more urgent to trade
    ROUND(
        (
            -- Blocking component (0-40 points)
            -- More prospects ahead = higher urgency
            CASE
                WHEN prospects_ahead >= 2 THEN 40
                WHEN prospects_ahead = 1 THEN 25
                ELSE 0
            END +

            -- ETA overlap component (0-30 points)
            -- Same arrival window = higher urgency
            CASE WHEN eta_overlap = 1 THEN 30 ELSE 0 END +

            -- FV gap component (0-20 points)
            -- Bigger gap to top prospect = lower trade value = higher urgency
            CASE
                WHEN (max_fv_at_position - fv) >= 10 THEN 20
                WHEN (max_fv_at_position - fv) >= 5 THEN 10
                ELSE 0
            END +

            -- Prospect arrival component (0-10 points)
            -- Sooner arrival = more urgent
            CASE
                WHEN eta = 2025 THEN 10
                WHEN eta = 2026 THEN 7
                WHEN eta = 2027 THEN 4
                ELSE 0
            END
        ),
        0
    ) as trade_urgency_score,

    -- FV gap (how far behind top prospect?)
    max_fv_at_position - fv as fv_gap_to_top,

    -- Component-based prospect blocking value adjustment
    -- Captures: playing time scarcity, development risk, trade desperation, organizational logjam
    -- Blocked prospects lose value (uncertainty, seller desperation)
    -- Top prospects gain value (clear path to playing time = higher certainty)
    CASE
        -- Severe block: -$3-5M (2+ ahead, ETA overlap)
        -- Playing time scarcity + development risk + seller desperation
        WHEN prospects_ahead >= 2 AND eta_overlap = 1 THEN
            -3000000.0 - (prospects_ahead - 2) * 1000000  -- -$3M base, -$1M per additional prospect

        -- Moderate block: -$2-3M (1 ahead, ETA overlap)
        -- Competing for same job in same window
        WHEN prospects_ahead >= 1 AND eta_overlap = 1 THEN
            -2000000.0 - (max_fv_at_position - fv) * 50000  -- -$2M base, FV gap penalty

        -- Mild block: -$1-2M (ahead but different windows)
        -- Less urgent, but still organizational depth chart conflict
        WHEN prospects_ahead >= 1 AND eta_overlap = 0 THEN
            -1000000.0 - (max_fv_at_position - fv) * 30000  -- -$1M base, smaller FV gap penalty

        -- Top prospect at position: +$1-2M premium
        -- Clear path to playing time = higher certainty = higher value
        -- Premium scales with position depth (more competition overcome = higher premium)
        WHEN prospects_ahead = 0 AND prospects_at_position >= 2 THEN
            1000000.0 + (prospects_at_position - 2) * 500000  -- +$1M base, +$0.5M per prospect beaten out

        -- No blocking scenario: no adjustment
        ELSE 0.0
    END as prospect_blocking_value_component

FROM blocking_scenarios
ORDER BY
    CASE
        WHEN blocking_tier = 'severe_block' THEN 1
        WHEN blocking_tier = 'moderate_block' THEN 2
        WHEN blocking_tier = 'mild_block' THEN 3
        ELSE 4
    END,
    trade_urgency_score DESC,
    fv DESC
