-- ============================================================================
-- 03_views_batting_bowling.sql
-- Oracle Analytical Views for Batting, Bowling, Season Leaders, & Power BI Cards
-- ============================================================================

-- 1. Career Batting Stats (Excludes Super Overs; exact Not-Out & Legal Ball math)
CREATE OR REPLACE VIEW VW_CAREER_BATTING_STATS AS
SELECT
    p.player_id,
    p.player_name,
    p.is_verified_sample,
    COUNT(DISTINCT b.match_id)                                               AS matches_batted,
    COUNT(*)                                                                 AS innings,
    SUM(b.is_not_out)                                                        AS not_outs,
    SUM(b.is_out)                                                            AS dismissals,
    SUM(b.runs_scored)                                                       AS total_runs,
    SUM(b.balls_faced)                                                       AS total_balls_faced,
    MAX(b.runs_scored)                                                       AS highest_score,
    SUM(CASE WHEN b.runs_scored BETWEEN 50 AND 99 THEN 1 ELSE 0 END)         AS fifties,
    SUM(CASE WHEN b.runs_scored >= 100 THEN 1 ELSE 0 END)                    AS hundreds,
    SUM(b.fours)                                                             AS total_fours,
    SUM(b.sixes)                                                             AS total_sixes,
    ROUND(SUM(b.runs_scored) / NULLIF(SUM(b.is_out), 0), 2)                  AS batting_average,
    ROUND((SUM(b.runs_scored) / NULLIF(SUM(b.balls_faced), 0)) * 100, 2)     AS strike_rate,
    ROUND(((SUM(b.fours) * 4 + SUM(b.sixes) * 6) / NULLIF(SUM(b.runs_scored), 0)) * 100, 2) AS boundary_pct
FROM FACT_BATTING_INNINGS b
JOIN DIM_PLAYER p ON b.player_id = p.player_id
WHERE b.is_super_over = 0
GROUP BY p.player_id, p.player_name, p.is_verified_sample;

-- 2. Career Bowling Stats (Excludes Super Overs & Run-Outs from Wickets)
CREATE OR REPLACE VIEW VW_CAREER_BOWLING_STATS AS
SELECT
    p.player_id,
    p.player_name,
    p.is_verified_sample,
    COUNT(DISTINCT bw.match_id)                                              AS matches_bowled,
    COUNT(*)                                                                 AS innings_bowled,
    SUM(bw.legal_balls_bowled)                                               AS legal_balls_bowled,
    FLOOR(SUM(bw.legal_balls_bowled) / 6)
        || '.' || MOD(SUM(bw.legal_balls_bowled), 6)                         AS overs_display,
    SUM(bw.runs_conceded)                                                    AS runs_conceded,
    SUM(bw.wickets_taken)                                                    AS total_wickets,
    SUM(bw.dot_balls)                                                        AS dot_balls,
    SUM(bw.wides_conceded)                                                   AS wides_conceded,
    SUM(bw.noballs_conceded)                                                 AS noballs_conceded,
    ROUND(SUM(bw.runs_conceded) / NULLIF(SUM(bw.wickets_taken), 0), 2)       AS bowling_average,
    ROUND(SUM(bw.runs_conceded) / NULLIF(SUM(bw.legal_balls_bowled) / 6, 0), 2) AS economy_rate,
    ROUND(SUM(bw.legal_balls_bowled) / NULLIF(SUM(bw.wickets_taken), 0), 2)  AS bowling_strike_rate,
    ROUND((SUM(bw.dot_balls) / NULLIF(SUM(bw.legal_balls_bowled), 0)) * 100, 2) AS dot_ball_pct
FROM FACT_BOWLING_INNINGS bw
JOIN DIM_PLAYER p ON bw.player_id = p.player_id
WHERE bw.is_super_over = 0
GROUP BY p.player_id, p.player_name, p.is_verified_sample;

-- 3. Season Batting Leaders (Orange Cap Race with DENSE_RANK for Ties)
CREATE OR REPLACE VIEW VW_SEASON_BATTING_LEADERS AS
WITH season_agg AS (
    SELECT
        s.season_id,
        s.season_year,
        p.player_id,
        p.player_name,
        COUNT(*)                                                             AS innings,
        SUM(b.is_not_out)                                                    AS not_outs,
        SUM(b.is_out)                                                        AS dismissals,
        SUM(b.runs_scored)                                                   AS season_runs,
        SUM(b.balls_faced)                                                   AS season_balls,
        ROUND(SUM(b.runs_scored) / NULLIF(SUM(b.is_out), 0), 2)              AS season_avg,
        ROUND((SUM(b.runs_scored) / NULLIF(SUM(b.balls_faced), 0)) * 100, 2) AS season_sr,
        SUM(b.fours)                                                         AS fours,
        SUM(b.sixes)                                                         AS sixes
    FROM FACT_BATTING_INNINGS b
    JOIN DIM_SEASON s ON b.season_id = s.season_id
    JOIN DIM_PLAYER p ON b.player_id = p.player_id
    WHERE b.is_super_over = 0
    GROUP BY s.season_id, s.season_year, p.player_id, p.player_name
)
SELECT
    sa.*,
    DENSE_RANK() OVER (PARTITION BY sa.season_year ORDER BY sa.season_runs DESC) AS season_run_dense_rank,
    RANK()       OVER (PARTITION BY sa.season_year ORDER BY sa.season_runs DESC) AS season_run_comp_rank
FROM season_agg sa;

-- 4. Season Bowling Leaders (Purple Cap Race with DENSE_RANK for Ties)
CREATE OR REPLACE VIEW VW_SEASON_BOWLING_LEADERS AS
WITH season_bowl AS (
    SELECT
        s.season_id,
        s.season_year,
        p.player_id,
        p.player_name,
        COUNT(*)                                                                  AS innings_bowled,
        SUM(bw.legal_balls_bowled)                                                AS legal_balls,
        SUM(bw.runs_conceded)                                                     AS runs_conceded,
        SUM(bw.wickets_taken)                                                     AS season_wickets,
        ROUND(SUM(bw.runs_conceded) / NULLIF(SUM(bw.wickets_taken), 0), 2)        AS season_bowl_avg,
        ROUND(SUM(bw.runs_conceded) / NULLIF(SUM(bw.legal_balls_bowled) / 6, 0), 2) AS season_econ
    FROM FACT_BOWLING_INNINGS bw
    JOIN DIM_SEASON s ON bw.season_id = s.season_id
    JOIN DIM_PLAYER p ON bw.player_id = p.player_id
    WHERE bw.is_super_over = 0
    GROUP BY s.season_id, s.season_year, p.player_id, p.player_name
)
SELECT
    sb.*,
    DENSE_RANK() OVER (PARTITION BY sb.season_year ORDER BY sb.season_wickets DESC, sb.season_econ ASC) AS season_wicket_dense_rank
FROM season_bowl sb;

-- 5. Phase-Wise Batting & Bowling Performance (Powerplay / Middle / Death)
CREATE OR REPLACE VIEW VW_PHASE_PERFORMANCE AS
SELECT
    p.player_id,
    p.player_name,
    d.match_phase,
    SUM(CASE WHEN d.batter_id = p.player_id THEN d.batsman_runs ELSE 0 END)           AS phase_runs_scored,
    SUM(CASE WHEN d.batter_id = p.player_id THEN d.batter_legal_ball_flag ELSE 0 END) AS phase_balls_faced,
    ROUND(
        (SUM(CASE WHEN d.batter_id = p.player_id THEN d.batsman_runs ELSE 0 END)
        / NULLIF(SUM(CASE WHEN d.batter_id = p.player_id THEN d.batter_legal_ball_flag ELSE 0 END), 0)) * 100,
        2
    ) AS phase_bat_sr,
    SUM(CASE WHEN d.bowler_id = p.player_id THEN d.is_bowler_wicket ELSE 0 END)       AS phase_wickets,
    SUM(CASE WHEN d.bowler_id = p.player_id THEN d.bowler_runs_conceded ELSE 0 END)   AS phase_runs_conceded,
    SUM(CASE WHEN d.bowler_id = p.player_id THEN d.bowler_legal_ball_flag ELSE 0 END) AS phase_balls_bowled,
    ROUND(
        SUM(CASE WHEN d.bowler_id = p.player_id THEN d.bowler_runs_conceded ELSE 0 END)
        / NULLIF(SUM(CASE WHEN d.bowler_id = p.player_id THEN d.bowler_legal_ball_flag ELSE 0 END) / 6, 0),
        2
    ) AS phase_economy
FROM FACT_DELIVERIES d
JOIN DIM_PLAYER p ON p.player_id IN (d.batter_id, d.bowler_id)
WHERE d.is_super_over = 0
GROUP BY p.player_id, p.player_name, d.match_phase;

-- 6. Unified Power BI Player Card View
CREATE OR REPLACE VIEW VW_POWERBI_PLAYER_CARDS AS
SELECT
    p.player_id,
    p.player_name,
    p.is_verified_sample,
    NVL(bat.innings, 0)             AS bat_innings,
    NVL(bat.not_outs, 0)            AS bat_not_outs,
    NVL(bat.total_runs, 0)          AS total_runs,
    bat.batting_average,
    bat.strike_rate,
    NVL(bat.highest_score, 0)       AS highest_score,
    NVL(bat.fifties, 0)             AS fifties,
    NVL(bat.hundreds, 0)            AS hundreds,
    NVL(bat.total_fours, 0)         AS total_fours,
    NVL(bat.total_sixes, 0)         AS total_sixes,
    NVL(bowl.innings_bowled, 0)     AS bowl_innings,
    NVL(bowl.total_wickets, 0)      AS total_wickets,
    bowl.bowling_average,
    bowl.economy_rate,
    bowl.bowling_strike_rate,
    NVL(bowl.dot_balls, 0)          AS dot_balls,
    DENSE_RANK() OVER (ORDER BY NVL(bat.total_runs, 0) DESC)     AS career_runs_rank,
    DENSE_RANK() OVER (ORDER BY NVL(bowl.total_wickets, 0) DESC) AS career_wickets_rank
FROM DIM_PLAYER p
LEFT JOIN VW_CAREER_BATTING_STATS bat  ON p.player_id = bat.player_id
LEFT JOIN VW_CAREER_BOWLING_STATS bowl ON p.player_id = bowl.player_id;
