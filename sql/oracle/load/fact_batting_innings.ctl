OPTIONS (SKIP=1, DIRECT=TRUE)
LOAD DATA
INFILE '../../data/processed/fact_batting_innings.csv'
APPEND INTO TABLE FACT_BATTING_INNINGS
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  bat_inning_id,
  match_id,
  season_id,
  inning,
  player_id,
  batting_team_id,
  bowling_team_id,
  runs_scored,
  balls_faced,
  fours,
  sixes,
  is_out,
  is_not_out,
  dismissal_kind,
  is_super_over
)
