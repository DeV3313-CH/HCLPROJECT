# Star Schema & Data Model Diagram

## 1. Architecture Overview
The warehouse follows a **Kimball Star Schema** designed in **Oracle SQL** and consumed directly by **Power BI** via Import or DirectQuery mode.

- **Primary Granularity (`FACT_DELIVERIES`):** 1 row = 1 delivery (`match_id`, `inning`, `over`, `ball`, `delivery_seq`).
- **Pre-Aggregated Inning Facts (`FACT_BATTING_INNINGS`, `FACT_BOWLING_INNINGS`):** 1 row = 1 player-inning per match, optimizing Power BI Player Cards, Highest Score (`HS*`), 50s/100s, and Not-Out calculations without scanning millions of ball rows on every visual interaction.

---

## 2. Entity-Relationship (Star Schema) Diagram

```mermaid
erDiagram
    DIM_SEASON ||--o{ DIM_MATCH : "hosts"
    DIM_VENUE ||--o{ DIM_MATCH : "played_at"
    DIM_TEAM ||--o{ DIM_MATCH : "team1 / team2 / winner"
    DIM_MATCH ||--o{ FACT_DELIVERIES : "contains"
    DIM_TEAM ||--o{ FACT_DELIVERIES : "batting / bowling team"
    DIM_PLAYER ||--o{ FACT_DELIVERIES : "batter / non_striker / bowler / dismissed"

    DIM_MATCH ||--o{ FACT_BATTING_INNINGS : "summarizes"
    DIM_PLAYER ||--o{ FACT_BATTING_INNINGS : "batted_by"
    DIM_TEAM ||--o{ FACT_BATTING_INNINGS : "for_team"

    DIM_MATCH ||--o{ FACT_BOWLING_INNINGS : "summarizes"
    DIM_PLAYER ||--o{ FACT_BOWLING_INNINGS : "bowled_by"
    DIM_TEAM ||--o{ FACT_BOWLING_INNINGS : "for_team"

    DIM_SEASON {
        NUMBER season_id PK
        VARCHAR2 season_label
        NUMBER season_year
    }

    DIM_TEAM {
        NUMBER team_id PK
        VARCHAR2 canonical_name
        VARCHAR2 short_code
        VARCHAR2 legacy_aliases
        CHAR is_active
    }

    DIM_VENUE {
        NUMBER venue_id PK
        VARCHAR2 venue_name
        VARCHAR2 city
    }

    DIM_PLAYER {
        NUMBER player_id PK
        VARCHAR2 player_name
        VARCHAR2 batting_role_hint
        CHAR is_verified_sample
    }

    DIM_MATCH {
        NUMBER match_id PK
        NUMBER season_id FK
        NUMBER venue_id FK
        DATE match_date
        NUMBER team1_id FK
        NUMBER team2_id FK
        NUMBER toss_winner_id FK
        VARCHAR2 toss_decision
        VARCHAR2 result_type
        NUMBER dl_applied
        NUMBER winner_id FK
        NUMBER win_by_runs
        NUMBER win_by_wickets
        NUMBER player_of_match_id FK
    }

    FACT_DELIVERIES {
        NUMBER delivery_id PK
        NUMBER match_id FK
        NUMBER inning
        NUMBER batting_team_id FK
        NUMBER bowling_team_id FK
        NUMBER over_num
        NUMBER ball_num
        NUMBER legal_ball_flag
        VARCHAR2 match_phase
        NUMBER batter_id FK
        NUMBER non_striker_id FK
        NUMBER bowler_id FK
        NUMBER is_super_over
        NUMBER batsman_runs
        NUMBER wide_runs
        NUMBER bye_runs
        NUMBER legbye_runs
        NUMBER noball_runs
        NUMBER penalty_runs
        NUMBER extra_runs
        NUMBER total_runs
        NUMBER bowler_runs_conceded
        NUMBER is_wicket
        NUMBER is_bowler_wicket
        NUMBER player_dismissed_id FK
        VARCHAR2 dismissal_kind
        NUMBER fielder_id FK
        VARCHAR2 dq_ball_status
    }

    FACT_BATTING_INNINGS {
        NUMBER bat_inning_id PK
        NUMBER match_id FK
        NUMBER season_id FK
        NUMBER inning
        NUMBER player_id FK
        NUMBER batting_team_id FK
        NUMBER bowling_team_id FK
        NUMBER runs_scored
        NUMBER balls_faced
        NUMBER fours
        NUMBER sixes
        NUMBER is_out
        NUMBER is_not_out
        VARCHAR2 dismissal_kind
        NUMBER is_super_over
    }

    FACT_BOWLING_INNINGS {
        NUMBER bowl_inning_id PK
        NUMBER match_id FK
        NUMBER season_id FK
        NUMBER inning
        NUMBER player_id FK
        NUMBER bowling_team_id FK
        NUMBER batting_team_id FK
        NUMBER legal_balls_bowled
        NUMBER runs_conceded
        NUMBER wickets_taken
        NUMBER dot_balls
        NUMBER wides_conceded
        NUMBER noballs_conceded
        NUMBER is_super_over
    }
```

---

## 3. Drill-Down Hierarchies in Power BI
1. **Tournament Hierarchy:** `Season` → `Match Date / Match ID` → `Inning` → `Match Phase (Powerplay / Middle / Death)` → `Over`
2. **Team Hierarchy:** `Canonical Team` → `Season` → `Player`
3. **Player Comparison Pattern:** `DIM_PLAYER` (filtered directly on overview/cards) + disconnected `DIM_PLAYER_A` & `DIM_PLAYER_B` slicer tables for the side-by-side Player Comparison page.
