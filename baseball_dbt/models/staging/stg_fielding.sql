-- Standardize fielding data from raw table
-- Contains DRS, UZR, OAA for defensive evaluation (2010-2025)
{{ config(materialized='view') }}

SELECT
    player_id,
    mlbam_id,
    player_name,
    team_code,
    season,
    position,

    -- Playing time
    ROUND(innings, 1) as innings,
    games,

    -- Defensive metrics (composite measures)
    ROUND(drs, 1) as drs,           -- Defensive Runs Saved
    ROUND(uzr, 1) as uzr,           -- Ultimate Zone Rating
    oaa,                             -- Outs Above Average (Statcast, 2016+)
    ROUND(uzr_150, 1) as uzr_150,   -- Rate stat
    ROUND(def, 1) as def,           -- FanGraphs overall defensive value

    -- Component metrics
    arm,                             -- Arm runs above average
    ROUND(rng_r, 1) as range_r,     -- Range runs above average
    ROUND(err_r, 1) as error_r,     -- Error runs above average

    -- Catcher-specific
    ROUND(frm, 1) as frm,           -- Framing runs above average
    ROUND(r_sz, 1) as r_sz,         -- Strike zone runs
    ROUND(r_cera, 1) as r_cera,     -- Catcher ERA runs
    ROUND(r_sb, 1) as r_sb,         -- Stolen base runs
    ROUND(r_gdp, 1) as r_gdp,       -- GDP runs

    created_at

FROM raw_fielding_stats
WHERE innings >= 20  -- Minimum playing time for meaningful evaluation
