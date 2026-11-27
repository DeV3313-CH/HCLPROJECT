OPTIONS (SKIP=1, DIRECT=TRUE)
LOAD DATA
INFILE '../../data/processed/fact_deliveries.csv'
APPEND INTO TABLE FACT_DELIVERIES
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  delivery_id,
  match_id,
  inning,
  batting_team_id,
  bowling_team_id,
  over_num,
  ball_num,
  batter_legal_ball_flag,
  bowler_legal_ball_flag,
  match_phase,
  batter_id,
  non_striker_id,
  bowler_id,
  is_super_over,
  batsman_runs,
  wide_runs,
  bye_runs,
  legbye_runs,
  noball_runs,
  penalty_runs,
  extra_runs,
  total_runs,
  bowler_runs_conceded,
  is_wicket,
  is_batter_out,
  is_bowler_wicket,
  is_dot_ball,
  player_dismissed_id,
  dismissal_kind,
  fielder_id,
  dq_ball_status
)
