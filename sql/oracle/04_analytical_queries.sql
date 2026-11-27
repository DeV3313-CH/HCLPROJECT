-- ============================================================================
-- 04_analytical_queries.sql
-- Acceptance Criteria Verification, Tie Ranking, Not-Out Impact & DQ Audits
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Query 1: 5-Player Verification Against Official IPL Benchmarks (AC-1)
-- ----------------------------------------------------------------------------
WITH computed_through_2024 AS (
    SELECT
        p.player_name,
        COUNT(DISTINCT b.match_id)                                               AS comp_bat_matches,
        COUNT(b.bat_inning_id)                                                   AS comp_bat_innings,
        SUM(b.is_not_out)                                                        AS comp_not_outs,
        SUM(b.runs_scored)                                                       AS comp_runs,
        ROUND(SUM(b.runs_scored) / NULLIF(SUM(b.is_out), 0), 2)                  AS comp_bat_avg,
        ROUND((SUM(b.runs_scored) / NULLIF(SUM(b.balls_faced), 0)) * 100, 2)     AS comp_bat_sr
    FROM DIM_PLAYER p
    LEFT JOIN FACT_BATTING_INNINGS b
        ON p.player_id = b.player_id AND b.is_super_over = 0
    LEFT JOIN DIM_SEASON s
        ON b.season_id = s.season_id
    WHERE p.is_verified_sample = 'Y'
      AND (s.season_year IS NULL OR s.season_year <= 2024)
    GROUP BY p.player_name
),
computed_bowl_2024 AS (
    SELECT
        p.player_name,
        SUM(bw.wickets_taken)                                                       AS comp_wickets,
        ROUND(SUM(bw.runs_conceded) / NULLIF(SUM(bw.wickets_taken), 0), 2)          AS comp_bowl_avg,
        ROUND(SUM(bw.runs_conceded) / NULLIF(SUM(bw.legal_balls_bowled) / 6, 0), 2) AS comp_economy
    FROM DIM_PLAYER p
    LEFT JOIN FACT_BOWLING_INNINGS bw
        ON p.player_id = bw.player_id AND bw.is_super_over = 0
    LEFT JOIN DIM_SEASON s
        ON bw.season_id = s.season_id
    WHERE p.is_verified_sample = 'Y'
      AND (s.season_year IS NULL OR s.season_year <= 2024)
    GROUP BY p.player_name
)
SELECT
    r.player_name,
    r.official_runs,
    cb.comp_runs,
    (cb.comp_runs - r.official_runs)             AS runs_delta,
    r.official_not_outs,
    cb.comp_not_outs,
    (cb.comp_not_outs - r.official_not_outs)     AS not_outs_delta,
    r.official_bat_avg,
    cb.comp_bat_avg,
    r.official_bat_sr,
    cb.comp_bat_sr,
    r.official_wickets,
    bw.comp_wickets,
    (bw.comp_wickets - r.official_wickets)       AS wickets_delta,
    r.official_economy,
    bw.comp_economy
FROM REF_OFFICIAL_PLAYER_STATS r
LEFT JOIN computed_through_2024 cb ON r.player_name = cb.player_name
LEFT JOIN computed_bowl_2024 bw    ON r.player_name = bw.player_name
ORDER BY r.official_runs DESC;

-- ----------------------------------------------------------------------------
-- Query 2: Not-Out Innings Impact Analysis (Why Naive Average Fails)
-- Demonstrates the exact gap between Runs/Innings vs Runs/(Innings - Not_Outs)
-- ----------------------------------------------------------------------------
SELECT
    player_name,
    innings,
    not_outs,
    dismissals,
    total_runs,
    batting_average                                               AS official_avg,
    ROUND(total_runs / NULLIF(innings, 0), 2)                     AS naive_avg_ignoring_not_outs,
    ROUND(batting_average - (total_runs / NULLIF(innings, 0)), 2) AS not_out_avg_uplift
FROM VW_CAREER_BATTING_STATS
WHERE innings >= 50
ORDER BY not_out_avg_uplift DESC
FETCH FIRST 15 ROWS ONLY;

-- ----------------------------------------------------------------------------
-- Query 3: Top 3 Batting & Bowling Performers by Season (Tie-Aware DENSE_RANK)
-- ----------------------------------------------------------------------------
SELECT
    season_year,
    season_run_dense_rank AS rank_pos,
    player_name,
    innings,
    not_outs,
    season_runs,
    season_avg,
    season_sr
FROM VW_SEASON_BATTING_LEADERS
WHERE season_run_dense_rank <= 3
ORDER BY season_year DESC, season_run_dense_rank ASC, season_sr DESC;

-- Detect explicit ties in season batting or bowling leaderboards
SELECT
    season_year,
    season_run_dense_rank,
    season_runs,
    COUNT(*)                                                   AS tied_player_count,
    LISTAGG(player_name, ', ') WITHIN GROUP (ORDER BY player_name) AS tied_players
FROM VW_SEASON_BATTING_LEADERS
WHERE season_run_dense_rank <= 5
GROUP BY season_year, season_run_dense_rank, season_runs
HAVING COUNT(*) > 1
ORDER BY season_year DESC;

-- ----------------------------------------------------------------------------
-- Query 4: Missing Balls & Data Quality Anomaly Audit
-- ----------------------------------------------------------------------------
SELECT
    dq_ball_status,
    COUNT(*) AS delivery_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 4) AS pct_of_deliveries
FROM FACT_DELIVERIES
GROUP BY dq_ball_status
ORDER BY delivery_count DESC;

-- ----------------------------------------------------------------------------
-- Query 5: Qualified Career Strike Rate & Economy Leaders (Min Thresholds)
-- ----------------------------------------------------------------------------
SELECT
    DENSE_RANK() OVER (ORDER BY strike_rate DESC) AS sr_dense_rank,
    player_name,
    innings,
    total_runs,
    total_balls_faced,
    batting_average,
    strike_rate
FROM VW_CAREER_BATTING_STATS
WHERE total_runs >= 1500
ORDER BY sr_dense_rank ASC
FETCH FIRST 15 ROWS ONLY;

SELECT
    DENSE_RANK() OVER (ORDER BY economy_rate ASC) AS econ_dense_rank,
    player_name,
    innings_bowled,
    overs_display,
    total_wickets,
    bowling_average,
    economy_rate
FROM VW_CAREER_BOWLING_STATS
WHERE legal_balls_bowled >= 1200
ORDER BY econ_dense_rank ASC
FETCH FIRST 15 ROWS ONLY;
