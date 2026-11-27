# Data Quality Report & Verification Framework

> **How to generate live counts on your Kaggle download:**
> ```bash
> python -m src.cleaning --matches data/raw/matches.csv --deliveries data/raw/deliveries.csv
> python -m src.data_quality --matches data/raw/matches.csv --deliveries data/raw/deliveries.csv --output docs/data_quality_report_live.md
> python -m src.verify_5_players --max-season 2024
> ```

---

## 1. Data Quality Rules Enforced

| Check ID | Scope | Issue Found in Raw Kaggle / Cricsheet Data | Automated Remediation & Audit |
|----------|-------|----------------------------------------------|-------------------------------|
| **DQ-01** | `deliveries.ball` | Null or missing ball numbers within an over | Sequential 1-based imputation grouped by `(match_id, inning, over_num)`; flagged as `IMPUTED_BALL` in `FACT_DELIVERIES.dq_ball_status` |
| **DQ-02** | `deliveries.over` | Missing `over` values in rare rows | Forward/backward filled within `(match_id, inning)`; flagged `IMPUTED_OVER` |
| **DQ-03** | `over_num` range | Values `< 0` or `> 19` in regular innings | Flagged `ANOMALY_OVER_RANGE` for inspection |
| **DQ-04** | Super Overs | `inning > 2` or `is_super_over = 1` | Isolated via `is_super_over = 1` and excluded from official career/season batting & bowling views |
| **DQ-05** | Not-Out Innings | Counting `non_striker` 0-ball appearances & `retired hurt` | `FACT_BATTING_INNINGS` unions `batter` + `non_striker`; `retired hurt` / `retired not out` yield `is_out = 0`, preserving Not-Out status |
| **DQ-06** | Legal Balls (Batting vs Bowling) | Wides & no-balls treated inconsistently | `batter_legal_ball_flag` excludes wides (`wide_runs = 0`) but **includes** no-balls; `bowler_legal_ball_flag` excludes **both** wides and no-balls |
| **DQ-07** | Bowler Wicket Credit | Run-outs and retired hurts attributed to bowler | `is_bowler_wicket = 1` restricted strictly to `caught`, `bowled`, `lbw`, `stumped`, `caught and bowled`, `hit wicket` |
| **DQ-08** | Team & Player Naming Drift | Franchise rebrands (*Delhi Daredevils → Delhi Capitals*, *Kings XI Punjab → Punjab Kings*, *RCB* spelling) & Cricsheet initials (`V Kohli`, `RG Sharma`, `JJ Bumrah`) | Standardized via `TEAM_CANONICAL_MAP` and `PLAYER_ALIAS_MAP` in `src/cleaning.py` |
| **DQ-09** | Ties in Leaderboard Rank | `ROW_NUMBER()` arbitrarily breaks equal season totals | Replaced with `DENSE_RANK()` in Oracle SQL and `RANKX(..., DESC, Dense)` in DAX |
| **DQ-10** | Referential Integrity | Orphan deliveries or missing match dates | Verified `orphan_match_deliveries = 0` before Oracle FK enforcement; logged in `DQ_AUDIT_LOG` |

---

## 2. Five-Player Official Reconciliation Targets (Through IPL 2024)

Reference benchmark stored in [`data/reference/official_ipl_stats_5_players.csv`](../data/reference/official_ipl_stats_5_players.csv) and Oracle table `REF_OFFICIAL_PLAYER_STATS`:

| Player | Role | Official Runs | Official Not Outs | Official Bat Avg | Official Bat SR | Official Wickets | Official Economy |
|--------|------|--------------:|------------------:|-----------------:|----------------:|-----------------:|-----------------:|
| **Virat Kohli** | Batter | 8,004 | 37 | 38.67 | 131.97 | 4 | 8.80 |
| **Rohit Sharma** | Batter | 6,628 | 29 | 29.72 | 131.14 | 15 | 8.02 |
| **MS Dhoni** | Wicketkeeper-Batter | 5,243 | 95 | 39.13 | 137.54 | 0 | — |
| **Jasprit Bumrah** | Bowler | 69 | 21 | 9.86 | 88.46 | 165 | 6.98 |
| **Rashid Khan** | All-Rounder | 545 | 21 | 13.97 | 156.16 | 149 | 6.82 |

> **Note on Dataset Cutoffs:** If your Kaggle CSV includes IPL 2025+ matches, pass `--max-season 2024` to `src.verify_5_players` (and use the `season_year <= 2024` filter in `04_analytical_queries.sql` Query 1) for an exact apples-to-apples reconciliation.
