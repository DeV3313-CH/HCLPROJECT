OPTIONS (SKIP=1, DIRECT=TRUE)
LOAD DATA
INFILE '../../data/processed/fact_bowling_innings.csv'
APPEND INTO TABLE FACT_BOWLING_INNINGS
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  bowl_inning_id,
  match_id,
  season_id,
  inning,
  player_id,
  bowling_team_id,
  batting_team_id,
  legal_balls_bowled,
  runs_conceded,
  wickets_taken,
  dot_balls,
  wides_conceded,
  noballs_conceded,
  is_super_over
)
