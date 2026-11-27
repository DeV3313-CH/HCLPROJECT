-- ============================================================================
-- 01_ddl_star_schema.sql
-- Oracle Database Star Schema DDL for IPL Player Performance Dashboard
-- Compatible with Oracle 12c / 19c / 21c / 23ai
-- ============================================================================

-- Clean teardown (ignore errors on first run)
BEGIN
    FOR t IN (
        SELECT table_name FROM user_tables
        WHERE table_name IN (
            'FACT_BOWLING_INNINGS',
            'FACT_BATTING_INNINGS',
            'FACT_DELIVERIES',
            'DIM_MATCH',
            'DIM_PLAYER',
            'DIM_VENUE',
            'DIM_TEAM',
            'DIM_SEASON',
            'REF_OFFICIAL_PLAYER_STATS',
            'DQ_AUDIT_LOG'
        )
    ) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
END;
/

-- ----------------------------------------------------------------------------
-- 1. Dimension Tables
-- ----------------------------------------------------------------------------

CREATE TABLE DIM_SEASON (
    season_id     NUMBER(10)    NOT NULL,
    season_label  VARCHAR2(20)  NOT NULL,
    season_year   NUMBER(4)     NOT NULL,
    CONSTRAINT PK_DIM_SEASON PRIMARY KEY (season_id),
    CONSTRAINT UQ_DIM_SEASON_YEAR UNIQUE (season_year)
);

CREATE TABLE DIM_TEAM (
    team_id         NUMBER(10)    NOT NULL,
    canonical_name  VARCHAR2(100) NOT NULL,
    short_code      VARCHAR2(10)  NOT NULL,
    CONSTRAINT PK_DIM_TEAM PRIMARY KEY (team_id),
    CONSTRAINT UQ_DIM_TEAM_NAME UNIQUE (canonical_name)
);

CREATE TABLE DIM_VENUE (
    venue_id    NUMBER(10)    NOT NULL,
    venue_name  VARCHAR2(200) NOT NULL,
    city        VARCHAR2(100) NOT NULL,
    CONSTRAINT PK_DIM_VENUE PRIMARY KEY (venue_id)
);

CREATE TABLE DIM_PLAYER (
    player_id           NUMBER(10)    NOT NULL,
    player_name         VARCHAR2(120) NOT NULL,
    is_verified_sample  CHAR(1)       DEFAULT 'N' NOT NULL,
    CONSTRAINT PK_DIM_PLAYER PRIMARY KEY (player_id),
    CONSTRAINT UQ_DIM_PLAYER_NAME UNIQUE (player_name),
    CONSTRAINT CHK_DIM_PLAYER_SAMPLE CHECK (is_verified_sample IN ('Y', 'N'))
);

CREATE TABLE DIM_MATCH (
    match_id           NUMBER(10)   NOT NULL,
    season_id          NUMBER(10)   NOT NULL,
    venue_id           NUMBER(10)   NOT NULL,
    match_date         DATE,
    team1_id           NUMBER(10)   NOT NULL,
    team2_id           NUMBER(10)   NOT NULL,
    toss_winner_id     NUMBER(10),
    toss_decision      VARCHAR2(20),
    result_type        VARCHAR2(30),
    dl_applied         NUMBER(1)    DEFAULT 0 NOT NULL,
    winner_id          NUMBER(10),
    win_by_runs        NUMBER(5)    DEFAULT 0 NOT NULL,
    win_by_wickets     NUMBER(2)    DEFAULT 0 NOT NULL,
    player_of_match_id NUMBER(10),
    CONSTRAINT PK_DIM_MATCH PRIMARY KEY (match_id),
    CONSTRAINT FK_MATCH_SEASON  FOREIGN KEY (season_id) REFERENCES DIM_SEASON (season_id),
    CONSTRAINT FK_MATCH_VENUE   FOREIGN KEY (venue_id) REFERENCES DIM_VENUE (venue_id),
    CONSTRAINT FK_MATCH_TEAM1   FOREIGN KEY (team1_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT FK_MATCH_TEAM2   FOREIGN KEY (team2_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT FK_MATCH_TOSS    FOREIGN KEY (toss_winner_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT FK_MATCH_WINNER  FOREIGN KEY (winner_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT FK_MATCH_POM     FOREIGN KEY (player_of_match_id) REFERENCES DIM_PLAYER (player_id),
    CONSTRAINT CHK_MATCH_DL     CHECK (dl_applied IN (0, 1))
);

-- ----------------------------------------------------------------------------
-- 2. Fact Tables
-- ----------------------------------------------------------------------------

CREATE TABLE FACT_DELIVERIES (
    delivery_id             NUMBER(12)    NOT NULL,
    match_id                NUMBER(10)    NOT NULL,
    inning                  NUMBER(2)     NOT NULL,
    batting_team_id         NUMBER(10)    NOT NULL,
    bowling_team_id         NUMBER(10)    NOT NULL,
    over_num                NUMBER(3)     NOT NULL,
    ball_num                NUMBER(3)     NOT NULL,
    batter_legal_ball_flag  NUMBER(1)     NOT NULL,
    bowler_legal_ball_flag  NUMBER(1)     NOT NULL,
    match_phase             VARCHAR2(20)  NOT NULL,
    batter_id               NUMBER(10)    NOT NULL,
    non_striker_id          NUMBER(10)    NOT NULL,
    bowler_id               NUMBER(10)    NOT NULL,
    is_super_over           NUMBER(1)     DEFAULT 0 NOT NULL,
    batsman_runs            NUMBER(3)     DEFAULT 0 NOT NULL,
    wide_runs               NUMBER(3)     DEFAULT 0 NOT NULL,
    bye_runs                NUMBER(3)     DEFAULT 0 NOT NULL,
    legbye_runs             NUMBER(3)     DEFAULT 0 NOT NULL,
    noball_runs             NUMBER(3)     DEFAULT 0 NOT NULL,
    penalty_runs            NUMBER(3)     DEFAULT 0 NOT NULL,
    extra_runs              NUMBER(3)     DEFAULT 0 NOT NULL,
    total_runs              NUMBER(3)     DEFAULT 0 NOT NULL,
    bowler_runs_conceded    NUMBER(3)     DEFAULT 0 NOT NULL,
    is_wicket               NUMBER(1)     DEFAULT 0 NOT NULL,
    is_batter_out           NUMBER(1)     DEFAULT 0 NOT NULL,
    is_bowler_wicket        NUMBER(1)     DEFAULT 0 NOT NULL,
    is_dot_ball             NUMBER(1)     DEFAULT 0 NOT NULL,
    player_dismissed_id     NUMBER(10),
    dismissal_kind          VARCHAR2(40),
    fielder_id              NUMBER(10),
    dq_ball_status          VARCHAR2(30)  DEFAULT 'OK' NOT NULL,
    CONSTRAINT PK_FACT_DELIVERIES PRIMARY KEY (delivery_id),
    CONSTRAINT FK_DEL_MATCH       FOREIGN KEY (match_id) REFERENCES DIM_MATCH (match_id),
    CONSTRAINT FK_DEL_BAT_TEAM    FOREIGN KEY (batting_team_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT FK_DEL_BOWL_TEAM   FOREIGN KEY (bowling_team_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT FK_DEL_BATTER      FOREIGN KEY (batter_id) REFERENCES DIM_PLAYER (player_id),
    CONSTRAINT FK_DEL_NONSTRIKER  FOREIGN KEY (non_striker_id) REFERENCES DIM_PLAYER (player_id),
    CONSTRAINT FK_DEL_BOWLER      FOREIGN KEY (bowler_id) REFERENCES DIM_PLAYER (player_id),
    CONSTRAINT FK_DEL_DISMISSED   FOREIGN KEY (player_dismissed_id) REFERENCES DIM_PLAYER (player_id),
    CONSTRAINT FK_DEL_FIELDER     FOREIGN KEY (fielder_id) REFERENCES DIM_PLAYER (player_id),
    CONSTRAINT CHK_DEL_SUPER_OVER CHECK (is_super_over IN (0, 1)),
    CONSTRAINT CHK_DEL_PHASE      CHECK (match_phase IN ('Powerplay', 'Middle', 'Death', 'Super Over', 'Unknown'))
);

CREATE TABLE FACT_BATTING_INNINGS (
    bat_inning_id    NUMBER(12)    NOT NULL,
    match_id         NUMBER(10)    NOT NULL,
    season_id        NUMBER(10)    NOT NULL,
    inning           NUMBER(2)     NOT NULL,
    player_id        NUMBER(10)    NOT NULL,
    batting_team_id  NUMBER(10)    NOT NULL,
    bowling_team_id  NUMBER(10)    NOT NULL,
    runs_scored      NUMBER(4)     DEFAULT 0 NOT NULL,
    balls_faced      NUMBER(4)     DEFAULT 0 NOT NULL,
    fours            NUMBER(3)     DEFAULT 0 NOT NULL,
    sixes            NUMBER(3)     DEFAULT 0 NOT NULL,
    is_out           NUMBER(1)     DEFAULT 0 NOT NULL,
    is_not_out       NUMBER(1)     DEFAULT 1 NOT NULL,
    dismissal_kind   VARCHAR2(40),
    is_super_over    NUMBER(1)     DEFAULT 0 NOT NULL,
    CONSTRAINT PK_FACT_BAT_INN     PRIMARY KEY (bat_inning_id),
    CONSTRAINT FK_BAT_INN_MATCH    FOREIGN KEY (match_id) REFERENCES DIM_MATCH (match_id),
    CONSTRAINT FK_BAT_INN_SEASON   FOREIGN KEY (season_id) REFERENCES DIM_SEASON (season_id),
    CONSTRAINT FK_BAT_INN_PLAYER   FOREIGN KEY (player_id) REFERENCES DIM_PLAYER (player_id),
    CONSTRAINT FK_BAT_INN_TEAM     FOREIGN KEY (batting_team_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT FK_BAT_INN_OPP      FOREIGN KEY (bowling_team_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT CHK_BAT_OUT_SUM     CHECK (is_out + is_not_out = 1)
);

CREATE TABLE FACT_BOWLING_INNINGS (
    bowl_inning_id      NUMBER(12)  NOT NULL,
    match_id            NUMBER(10)  NOT NULL,
    season_id           NUMBER(10)  NOT NULL,
    inning              NUMBER(2)   NOT NULL,
    player_id           NUMBER(10)  NOT NULL,
    bowling_team_id     NUMBER(10)  NOT NULL,
    batting_team_id     NUMBER(10)  NOT NULL,
    legal_balls_bowled  NUMBER(4)   DEFAULT 0 NOT NULL,
    runs_conceded       NUMBER(4)   DEFAULT 0 NOT NULL,
    wickets_taken       NUMBER(2)   DEFAULT 0 NOT NULL,
    dot_balls           NUMBER(4)   DEFAULT 0 NOT NULL,
    wides_conceded      NUMBER(3)   DEFAULT 0 NOT NULL,
    noballs_conceded    NUMBER(3)   DEFAULT 0 NOT NULL,
    is_super_over       NUMBER(1)   DEFAULT 0 NOT NULL,
    CONSTRAINT PK_FACT_BOWL_INN    PRIMARY KEY (bowl_inning_id),
    CONSTRAINT FK_BOWL_INN_MATCH   FOREIGN KEY (match_id) REFERENCES DIM_MATCH (match_id),
    CONSTRAINT FK_BOWL_INN_SEASON  FOREIGN KEY (season_id) REFERENCES DIM_SEASON (season_id),
    CONSTRAINT FK_BOWL_INN_PLAYER  FOREIGN KEY (player_id) REFERENCES DIM_PLAYER (player_id),
    CONSTRAINT FK_BOWL_INN_TEAM    FOREIGN KEY (bowling_team_id) REFERENCES DIM_TEAM (team_id),
    CONSTRAINT FK_BOWL_INN_OPP     FOREIGN KEY (batting_team_id) REFERENCES DIM_TEAM (team_id)
);

-- ----------------------------------------------------------------------------
-- 3. Reference Benchmark & Data Quality Audit Tables
-- ----------------------------------------------------------------------------

CREATE TABLE REF_OFFICIAL_PLAYER_STATS (
    player_name          VARCHAR2(120) NOT NULL,
    cutoff_season        NUMBER(4)     NOT NULL,
    role                 VARCHAR2(40)  NOT NULL,
    official_matches     NUMBER(5),
    official_bat_innings NUMBER(5),
    official_not_outs    NUMBER(5),
    official_runs        NUMBER(7),
    official_bat_avg     NUMBER(6,2),
    official_bat_sr      NUMBER(6,2),
    official_wickets     NUMBER(5),
    official_bowl_avg    NUMBER(6,2),
    official_economy     NUMBER(5,2),
    CONSTRAINT PK_REF_OFFICIAL PRIMARY KEY (player_name, cutoff_season)
);

CREATE TABLE DQ_AUDIT_LOG (
    audit_id      NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    check_name    VARCHAR2(100) NOT NULL,
    table_name    VARCHAR2(60)  NOT NULL,
    issue_count   NUMBER(12)    NOT NULL,
    status        VARCHAR2(20)  NOT NULL,
    checked_at    TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    notes         VARCHAR2(400)
);

-- ----------------------------------------------------------------------------
-- 4. Performance Indexes
-- ----------------------------------------------------------------------------
CREATE INDEX IDX_DEL_MATCH       ON FACT_DELIVERIES (match_id, inning, over_num);
CREATE INDEX IDX_DEL_BATTER      ON FACT_DELIVERIES (batter_id, is_super_over);
CREATE INDEX IDX_DEL_BOWLER      ON FACT_DELIVERIES (bowler_id, is_super_over);
CREATE INDEX IDX_BAT_INN_PLAYER  ON FACT_BATTING_INNINGS (player_id, season_id, is_super_over);
CREATE INDEX IDX_BOWL_INN_PLAYER ON FACT_BOWLING_INNINGS (player_id, season_id, is_super_over);
CREATE INDEX IDX_MATCH_SEASON    ON DIM_MATCH (season_id, venue_id);
