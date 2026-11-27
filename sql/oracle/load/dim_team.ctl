OPTIONS (SKIP=1)
LOAD DATA
INFILE '../../data/processed/dim_team.csv'
APPEND INTO TABLE DIM_TEAM
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(team_id, canonical_name, short_code)
