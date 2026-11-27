OPTIONS (SKIP=1)
LOAD DATA
INFILE '../../data/processed/dim_season.csv'
APPEND INTO TABLE DIM_SEASON
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(season_id, season_label, season_year)
