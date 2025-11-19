-- Unified team rosters with standardized codes and roster tiers
-- Combines players from projections + prospects for all 30 teams
{{ config(materialized='table') }}

WITH all_players AS (
    -- Get all players with standardized team codes
    SELECT
        pv.player_id,
        pv.player_name,
        COALESCE(tc.official_code, pv.team) as team,
        tc.team_name,
        tc.division,
        tc.league,
        pv.position,
        pv.war,
        pv.flexibility_type,
        pv.prospect_fv,
        pv.player_value,
        pv.valuation_method,
        pv.value_tier,
        -- Categorize player type
        CASE
            WHEN pv.valuation_method = 'FV-Based (No Projection)' THEN 'Prospect'
            WHEN pv.war IS NOT NULL THEN 'MLB Player'
            ELSE 'Other'
        END as player_type
    FROM {{ ref('mart_player_values_complete') }} pv
    LEFT JOIN {{ ref('stg_team_codes') }} tc
        ON pv.team = tc.team_code
    WHERE pv.team IS NOT NULL
      AND pv.team != 'FA'  -- Exclude free agents
),

-- Calculate ranks first
player_ranks AS (
    SELECT
        *,
        -- Calculate positional rank within team
        ROW_NUMBER() OVER (
            PARTITION BY team, position
            ORDER BY COALESCE(war, 0) DESC, player_value DESC
        ) as position_rank,

        -- Calculate overall value rank within team
        ROW_NUMBER() OVER (
            PARTITION BY team
            ORDER BY player_value DESC
        ) as value_rank
    FROM all_players
),

-- Then assign roster tiers using the calculated ranks
roster_assignments AS (
    SELECT
        *,
        -- Assign roster tier
        CASE
            -- Prospects without MLB projections
            WHEN player_type = 'Prospect' AND war IS NULL THEN
                CASE
                    WHEN player_value >= 15000000 THEN 'Top Prospect'
                    WHEN player_value >= 8000000 THEN 'High Prospect'
                    WHEN player_value >= 3000000 THEN 'Org Depth'
                    ELSE 'Low Minors'
                END

            -- MLB players with projections
            WHEN player_type = 'MLB Player' THEN
                CASE
                    -- Starting lineup/rotation (top ~15 players by WAR + position)
                    WHEN war >= 3.0 THEN 'Starter'
                    WHEN war >= 1.5 AND position_rank <= 3 THEN 'Starter'

                    -- 26-man bench/bullpen
                    WHEN war >= 0.5 THEN 'Bench/Bullpen'
                    WHEN war >= 0.0 AND value_rank <= 26 THEN 'Bench/Bullpen'

                    -- 40-man depth
                    WHEN war >= -0.5 THEN '40-Man Depth'

                    -- Replacement level or below
                    ELSE 'Replacement'
                END

            ELSE 'Other'
        END as roster_tier,

        -- Playing time estimate (rough)
        CASE
            WHEN player_type = 'Prospect' AND war IS NULL THEN 0
            WHEN war >= 3.0 THEN 600  -- Everyday starter
            WHEN war >= 1.5 THEN 450  -- Regular starter
            WHEN war >= 0.5 THEN 250  -- Bench/platoon
            ELSE 100  -- Depth
        END as est_pa_ip

    FROM player_ranks
)

SELECT
    team,
    team_name,
    division,
    league,
    player_id,
    player_name,
    position,
    player_type,
    roster_tier,
    -- Performance metrics
    ROUND(COALESCE(war, 0), 2) as war,
    flexibility_type,
    prospect_fv,
    -- Value metrics
    ROUND(player_value / 1000000.0, 1) as value_millions,
    value_tier,
    valuation_method,
    -- Rankings
    position_rank,
    value_rank,
    est_pa_ip
FROM roster_assignments
ORDER BY
    team,
    value_rank
