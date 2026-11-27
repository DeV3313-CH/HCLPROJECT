-- ============================================================================
-- 02_load_instructions_and_staging.sql
-- Seeds official 5-player benchmark table and runs post-load DQ checks.
-- Load CSVs from data/processed/ via SQL*Loader (see sql/oracle/load/*.ctl)
-- or Oracle SQL Developer CSV Import in dependency order:
--   1. DIM_SEASON, DIM_TEAM, DIM_VENUE, DIM_PLAYER
--   2. DIM_MATCH
--   3. FACT_DELIVERIES, FACT_BATTING_INNINGS, FACT_BOWLING_INNINGS
-- ============================================================================

-- Seed Official IPL Career Benchmarks (through IPL 2024, Super Overs excluded)
MERGE INTO REF_OFFICIAL_PLAYER_STATS tgt
USING (
    SELECT 'Virat Kohli' AS player_name, 2024 AS cutoff_season, 'Batter' AS role,
           252 AS official_matches, 244 AS official_bat_innings, 37 AS official_not_outs,
           8004 AS official_runs, 38.67 AS official_bat_avg, 131.97 AS official_bat_sr,
           4 AS official_wickets, 92.00 AS official_bowl_avg, 8.80 AS official_economy FROM DUAL
    UNION ALL
    SELECT 'Rohit Sharma', 2024, 'Batter',
           257, 252, 29, 6628, 29.72, 131.14, 15, 30.20, 8.02 FROM DUAL
    UNION ALL
    SELECT 'MS Dhoni', 2024, 'Wicketkeeper-Batter',
           264, 229, 95, 5243, 39.13, 137.54, 0, NULL, NULL FROM DUAL
    UNION ALL
    SELECT 'Jasprit Bumrah', 2024, 'Bowler',
           133, 28, 21, 69, 9.86, 88.46, 165, 22.51, 6.98 FROM DUAL
    UNION ALL
    SELECT 'Rashid Khan', 2024, 'All-Rounder',
           121, 60, 21, 545, 13.97, 156.16, 149, 21.82, 6.82 FROM DUAL
) src
ON (tgt.player_name = src.player_name AND tgt.cutoff_season = src.cutoff_season)
WHEN MATCHED THEN UPDATE SET
    tgt.role                 = src.role,
    tgt.official_matches     = src.official_matches,
    tgt.official_bat_innings = src.official_bat_innings,
    tgt.official_not_outs    = src.official_not_outs,
    tgt.official_runs        = src.official_runs,
    tgt.official_bat_avg     = src.official_bat_avg,
    tgt.official_bat_sr      = src.official_bat_sr,
    tgt.official_wickets     = src.official_wickets,
    tgt.official_bowl_avg    = src.official_bowl_avg,
    tgt.official_economy     = src.official_economy
WHEN NOT MATCHED THEN INSERT (
    player_name, cutoff_season, role, official_matches, official_bat_innings,
    official_not_outs, official_runs, official_bat_avg, official_bat_sr,
    official_wickets, official_bowl_avg, official_economy
) VALUES (
    src.player_name, src.cutoff_season, src.role, src.official_matches, src.official_bat_innings,
    src.official_not_outs, src.official_runs, src.official_bat_avg, src.official_bat_sr,
    src.official_wickets, src.official_bowl_avg, src.official_economy
);
COMMIT;

-- Post-load Row Count Verification & DQ Logging
INSERT INTO DQ_AUDIT_LOG (check_name, table_name, issue_count, status, notes)
SELECT 'POST_LOAD_IMPUTED_BALLS', 'FACT_DELIVERIES', COUNT(*),
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'INFO_REPAIRED' END,
       'Count of deliveries where ball_num was imputed from missing raw CSV values'
FROM FACT_DELIVERIES
WHERE dq_ball_status <> 'OK';

INSERT INTO DQ_AUDIT_LOG (check_name, table_name, issue_count, status, notes)
SELECT 'POST_LOAD_SUPER_OVERS', 'FACT_DELIVERIES', COUNT(*),
       'INFO_ISOLATED',
       'Super Over deliveries isolated via is_super_over = 1'
FROM FACT_DELIVERIES
WHERE is_super_over = 1;

COMMIT;

-- Quick table row count summary
SELECT 'DIM_SEASON' AS table_name, COUNT(*) AS row_cnt FROM DIM_SEASON UNION ALL
SELECT 'DIM_TEAM',               COUNT(*) FROM DIM_TEAM UNION ALL
SELECT 'DIM_VENUE',              COUNT(*) FROM DIM_VENUE UNION ALL
SELECT 'DIM_PLAYER',             COUNT(*) FROM DIM_PLAYER UNION ALL
SELECT 'DIM_MATCH',              COUNT(*) FROM DIM_MATCH UNION ALL
SELECT 'FACT_DELIVERIES',        COUNT(*) FROM FACT_DELIVERIES UNION ALL
SELECT 'FACT_BATTING_INNINGS',   COUNT(*) FROM FACT_BATTING_INNINGS UNION ALL
SELECT 'FACT_BOWLING_INNINGS',   COUNT(*) FROM FACT_BOWLING_INNINGS;
