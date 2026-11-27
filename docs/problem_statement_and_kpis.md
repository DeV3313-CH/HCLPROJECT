# Problem Statement & KPI Definitions

## 1. Domain & Business Context
- **Domain:** Sports & Entertainment (Cricket Analytics — Indian Premier League)
- **Primary Users:** Franchise Analysts, Scouting Teams, Broadcasters, Fantasy & Fan Engagement Teams

## 2. Problem Statement
Raw ball-by-ball IPL datasets sourced from Kaggle/Cricsheet contain structural inconsistencies that distort official player statistics when aggregated naively:
1. **Not-Out Innings Distortion:** Counting every innings played instead of *dismissals* artificially deflates batting averages (especially for lower-middle-order finishers such as MS Dhoni, who has ~100 career not-outs).
2. **Extras & Legal Delivery Accounting:** Counting wides in batting balls faced deflates Strike Rate; counting wides/no-balls in bowling legal overs or byes/leg-byes in runs conceded corrupts Economy Rate and Bowling Strike Rate.
3. **Dismissal Credit Misattribution:** Crediting run-outs, retired-hurt, or obstructing-the-field dismissals to the bowler inflates bowler wicket tallies.
4. **Super Over Contamination:** Official IPL career records exclude Super Over deliveries (`is_super_over = 1`), whereas naive `GROUP BY` includes them.
5. **Franchise Rebranding & Naming Drift:** Teams such as *Delhi Daredevils → Delhi Capitals*, *Kings XI Punjab → Punjab Kings*, *Royal Challengers Bangalore → Royal Challengers Bengaluru*, and *Rising Pune Supergiants → Rising Pune Supergiant* split historical aggregates across aliases.
6. **Ties in Ranking & Missing Ball Numbers:** Standard `ROW_NUMBER()` breaks legitimate ties in Orange/Purple Cap races, while missing or out-of-sequence `ball`/`over` fields distort phase-wise (Powerplay, Middle, Death) analytics.

### Project Objective
Build an end-to-end, auditable analytics pipeline (**Python ETL → Oracle Star Schema → Power BI Interactive Dashboard**) that cleans raw Kaggle IPL ball-by-ball data, enforces official cricket scoring rules, verifies 5 benchmark players against official IPL statistics, and delivers interactive Player Cards, Season Leaders, and a Player Comparison dashboard.

---

## 3. Measurable Acceptance Criteria
| ID | Criterion | Verification Method |
|----|-----------|---------------------|
| AC-1 | **5-Player Accuracy:** Career Runs, Batting Average, Strike Rate, Not-Outs, Wickets, and Economy verified against official IPL benchmarks for Virat Kohli, Rohit Sharma, MS Dhoni, Jasprit Bumrah, and Rashid Khan. | `src/verify_5_players.py` & SQL query `04_analytical_queries.sql` |
| AC-2 | **Top Performers by Season:** Accurate Orange Cap (batting) & Purple Cap (bowling) leaderboards per season with `DENSE_RANK()` handling ties cleanly. | Oracle View `VW_SEASON_BATTING_LEADERS` / `VW_SEASON_BOWLING_LEADERS` & Power BI Season Leaders page |
| AC-3 | **Missing Balls & DQ Transparency:** Automated detection, deterministic repair/flagging, and audit logging of missing/anomalous `over`/`ball` records. | `src/cleaning.py` + `docs/data_quality_report.md` |
| AC-4 | **Player Comparison Page:** Interactive side-by-side comparison (`Player A` vs `Player B`) across career, phase, and season metrics in Power BI. | `powerbi/dax_measures.dax` + `powerbi/POWERBI_BUILD_GUIDE.md` |

---

## 4. Official Cricket KPI Definitions

> **Global Scope Filter for Official Career/Season Stats:** `is_super_over = 0` (Super Overs are flagged and excluded from official career aggregates, with an optional toggle in Power BI).

### A. Batting KPIs

| KPI | Formula | Edge-Case Rules |
|-----|---------|-----------------|
| **Matches Played** | `COUNT(DISTINCT match_id)` where player batted, bowled, or fielded | Uses match participation across deliveries |
| **Innings Batted (`INN`)** | `COUNT(DISTINCT match_id || '-' || inning)` where player appears as `batter` OR `non_striker` | Includes non-strikers who faced 0 balls at the crease |
| **Runs Scored (`RUNS`)** | `SUM(batsman_runs)` | Excludes wides, byes, leg-byes, penalty runs; includes runs off no-balls |
| **Balls Faced (`BF`)** | `COUNT(*)` where `wide_runs = 0` | **Wides are excluded**; **no-balls ARE included** as balls faced |
| **Dismissals (`OUTS`)** | `COUNT(*)` where `player_dismissed = player` AND `dismissal_kind NOT IN ('retired hurt', 'retired not out')` | `retired hurt` is **not** counted as an out; `retired out` **is** counted as an out |
| **Not Outs (`NO`)** | `INN - OUTS` | Clamped at `>= 0`; directly drives Batting Average |
| **Batting Average (`AVG`)** | `RUNS / NULLIF(OUTS, 0)` | Returns `NULL` (`N/A` in UI) if `OUTS = 0` |
| **Strike Rate (`SR`)** | `(RUNS / NULLIF(BF, 0)) * 100` | Precision rounded to 2 decimals |
| **Highest Score (`HS`)** | `MAX(inning_runs)` per `(match_id, inning)` | Annotated with `*` when player was not out in that highest-scoring innings |
| **50s / 100s** | Count of innings with `50 <= inning_runs <= 99` / `inning_runs >= 100` | Standard cricket milestones |
| **Boundary %** | `((4 * fours + 6 * sixes) / NULLIF(RUNS, 0)) * 100` | Where `batsman_runs = 4` (or `6`) and `is_boundary` |

### B. Bowling KPIs

| KPI | Formula | Edge-Case Rules |
|-----|---------|-----------------|
| **Legal Balls Bowled (`BB`)** | `COUNT(*)` where `wide_runs = 0 AND noball_runs = 0` | Excludes wides and no-balls; includes byes & leg-byes |
| **Overs Bowled (`OV`)** | `FLOOR(BB / 6) + (MOD(BB, 6) / 10)` (display) or `BB / 6.0` (math) | Always use decimal overs `BB / 6.0` for Economy math, never base-10 `.1–.5` notation |
| **Runs Conceded (`RC`)** | `SUM(batsman_runs + wide_runs + noball_runs)` | Excludes `bye_runs`, `legbye_runs`, and `penalty_runs` |
| **Wickets (`WKTS`)** | `COUNT(*)` where `player_dismissed IS NOT NULL` AND `dismissal_kind IN ('caught', 'bowled', 'lbw', 'stumped', 'caught and bowled', 'hit wicket')` | Excludes `'run out'`, `'retired hurt'`, `'retired out'`, `'obstructing the field'` |
| **Economy Rate (`ECON`)** | `RC / NULLIF(BB / 6.0, 0)` | Rounded to 2 decimals |
| **Bowling Average (`B_AVG`)** | `RC / NULLIF(WKTS, 0)` | Returns `NULL` if `WKTS = 0` |
| **Bowling Strike Rate (`B_SR`)** | `BB / NULLIF(WKTS, 0)` | Balls per wicket |
| **Dot Ball %** | `(COUNT(legal balls where total_runs = 0 OR batsman_runs+wide+noball = 0) / NULLIF(BB, 0)) * 100` | Official IPL dot ball: `wide_runs = 0 AND noball_runs = 0 AND batsman_runs = 0 AND bye_runs = 0 AND legbye_runs = 0` (i.e. `total_runs = 0` on legal ball) |

### C. Match Phase & Ranking KPIs
- **Powerplay:** `over BETWEEN 0 AND 5` (Overs 1–6 in 1-based cricket notation)
- **Middle Overs:** `over BETWEEN 6 AND 14` (Overs 7–15)
- **Death Overs:** `over BETWEEN 15 AND 19` (Overs 16–20)
- **Ranking Tie Policy:** Uses `DENSE_RANK() OVER (PARTITION BY season ORDER BY metric DESC)` in SQL and `RANKX(..., , , DESC, Dense)` in DAX so tied players share the exact same rank without gaps.
