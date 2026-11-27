OPTIONS (SKIP=1)
LOAD DATA
INFILE '../../data/processed/dim_player.csv'
APPEND INTO TABLE DIM_PLAYER
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(player_id, player_name, is_verified_sample)
