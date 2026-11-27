# Power BI Dashboard Build Guide (`.pbix`)

> **Important Note on `.pbix` Binary Packaging:** `.pbix` is a proprietary Microsoft Power BI Desktop compiled binary format. All model definitions, theme JSON, Power Query M ingestion scripts, and DAX measures are provided in this folder so you can assemble and save `IPL_Player_Performance_Dashboard.pbix` directly in **Power BI Desktop** in ~10 minutes.

---

## 1. Data Ingestion & Star Schema Wiring
1. Run `python -m src.cleaning` on your Kaggle CSVs (or load directly from your Oracle database via `Oracle.Database(...)`).
2. In **Power BI Desktop**, go to **Get Data → Text/CSV** (or **Oracle Database**) and import all 8 tables from `data/processed/`:
   - Dimensions: `dim_season`, `dim_team`, `dim_venue`, `dim_player`, `dim_match`
   - Facts: `fact_deliveries`, `fact_batting_innings`, `fact_bowling_innings`
3. Create **two disconnected slicer tables** (`DIM_PLAYER_A` and `DIM_PLAYER_B`) using the Power Query scripts in [`power_query_m_scripts.pq`](./power_query_m_scripts.pq) (do **not** wire relationships from `DIM_PLAYER_A`/`B` to the fact tables—the `TREATAS` DAX measures handle dynamic comparison).
4. Configure **Model View Relationships** (Single direction, `1:*`):
   - `dim_season[season_id]` → `dim_match[season_id]`, `fact_batting_innings[season_id]`, `fact_bowling_innings[season_id]`
   - `dim_match[match_id]` → `fact_deliveries[match_id]`, `fact_batting_innings[match_id]`, `fact_bowling_innings[match_id]`
   - `dim_player[player_id]` → `fact_batting_innings[player_id]`, `fact_bowling_innings[player_id]` (and `fact_deliveries[batter_id]` active; `bowler_id` inactive or via `USERELATIONSHIP` / phase measures)
   - `dim_team[team_id]` → `fact_batting_innings[batting_team_id]`, `fact_bowling_innings[bowling_team_id]`
5. Import the custom theme via **View → Themes → Browse for themes → [`IPL_Dashboard_Theme.json`](./IPL_Dashboard_Theme.json)**.
6. Paste the measures from [`dax_measures.dax`](./dax_measures.dax) into a dedicated `_Measures` table.

---

## 2. Dashboard Pages & Visual Layout

### Page 1: Executive Overview & Top Performers by Season
- **Global Slicers (Top Bar):** `Season Year` (Dropdown/Slider), `Team` (`canonical_name`), `Venue`, `Verified 5 Sample Players` toggle (`is_verified_sample`).
- **Top KPI Cards:** `Total Runs`, `Total Wickets`, `Batting Strike Rate`, `Bowling Economy`, `Matches Played`.
- **Visual 1 (Left):** *Orange Cap Leaderboard* — Table/Clustered Bar Chart (`DIM_PLAYER[player_name]`, `[Season Batting Rank (Dense)]`, `[Total Runs]`, `[Batting Average]`, `[Batting Strike Rate]`, `[Not Outs]`).
- **Visual 2 (Right):** *Purple Cap Leaderboard* — Table/Clustered Bar Chart (`DIM_PLAYER[player_name]`, `[Season Bowling Rank (Dense)]`, `[Total Wickets]`, `[Bowling Economy]`, `[Bowling Average]`, `[Dot Ball %]`).
- **Visual 3 (Bottom):** *Season Scoring & Boundary Trend* — Line & Stacked Column Chart (`season_year` on X-axis; `[Total Runs]` + `[Batting Strike Rate]`).

### Page 2: Player Cards & 5-Player Verification View
- **Player Selector Slicer:** Single-select Search Slicer on `DIM_PLAYER[player_name]` (default filter bookmark for the 5 benchmark players: Virat Kohli, Rohit Sharma, MS Dhoni, Jasprit Bumrah, Rashid Khan).
- **Batting Player Card Group:**
  - Multi-row / New Card Visual showing: `Batting Innings`, `Not Outs`, `Total Runs`, `Batting Average`, `Batting Strike Rate`, `Highest Score Label` (with `*` for not-out), `50s / 100s`, `Boundary %`.
- **Bowling Player Card Group:**
  - Multi-row / New Card Visual showing: `Bowling Innings`, `Overs Bowled Display`, `Total Wickets`, `Bowling Average`, `Bowling Economy`, `Bowling Strike Rate`, `Dot Ball %`.
- **Season-by-Season Sparkline / Matrix:** Rows = `season_year`, Values = `Total Runs`, `Batting Average`, `Total Wickets`, `Bowling Economy`.

### Page 3: Match & Phase Drill-Down (`Season → Match → Phase → Over`)
- **Drill-Down Hierarchy:** Create hierarchy on `DIM_SEASON[season_year]` → `DIM_MATCH[match_date]` → `FACT_DELIVERIES[match_phase]` → `FACT_DELIVERIES[over_num]`.
- **Visual 1:** Matrix / Stacked Column Chart with **Drill-Down enabled** (`Phase Runs`, `Phase Strike Rate`, `Phase Economy`).
- **Visual 2:** Phase Specialization Comparison (`Powerplay`, `Middle`, `Death` breakdown) for selected batter or bowler.

### Page 4: Player Comparison (`Player A` vs `Player B`)
- **Slicers:** Left slicer bound to `DIM_PLAYER_A[player_name]`; Right slicer bound to `DIM_PLAYER_B[player_name]`. Also include a shared `Season Year` slicer.
- **Side-by-Side KPI Cards:**
  - Left column (`Player A`): `Player A Runs`, `Player A Batting Avg`, `Player A Strike Rate`, `Player A Not Outs`, `Player A Wickets`, `Player A Economy`.
  - Center Delta Cards: `Runs Delta (A - B)`, `Wickets Delta (A - B)`.
  - Right column (`Player B`): `Player B Runs`, `Player B Batting Avg`, `Player B Strike Rate`, `Player B Not Outs`, `Player B Wickets`, `Player B Economy`.
- **Comparison Charts:**
  - Clustered Bar Chart comparing Batting Average, Strike Rate, and Boundary % side-by-side.
  - Dual-Line Chart over `DIM_SEASON[season_year]` tracking `Player A Runs` vs `Player B Runs` (or `Player A Wickets` vs `Player B Wickets`).

---

## 3. Save & Publish
Save the finished file as `powerbi/IPL_Player_Performance_Dashboard.pbix` (note: if the `.pbix` exceeds GitHub's 100 MB limit with full deliveries, keep `fact_deliveries` summarized or use Git LFS / store `.pbix` in Releases).
