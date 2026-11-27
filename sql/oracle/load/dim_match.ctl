OPTIONS (SKIP=1)
LOAD DATA
INFILE '../../data/processed/dim_match.csv'
APPEND INTO TABLE DIM_MATCH
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  match_id,
  season_id,
  venue_id,
  match_date DATE "YYYY-MM-DD",
  team1_id,
  team2_id,
  toss_winner_id,
  toss_decision,
  result_type,
  dl_applied,
  winner_id,
  win_by_runs,
  win_by_wickets,
  player_of_match_id
)
