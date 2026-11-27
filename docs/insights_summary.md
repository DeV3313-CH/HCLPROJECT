# IPL Player Performance — Analytical Insights Summary

## 1. Executive Insights from Verified Benchmark Players

1. **The "Not-Out Uplift" Effect in T20 Finishing (MS Dhoni Case Study):**
   - Across 229 batting innings through IPL 2024, **MS Dhoni** recorded **95 not-outs** (41.5% of his innings).
   - Dividing his 5,243 runs naively by 229 innings produces an average of **22.90**, whereas official dismissal-adjusted calculation (`5,243 / 134 dismissals`) yields **39.13** — a **+16.23 run uplift**, giving Dhoni a higher career batting average than top-order anchor **Virat Kohli (38.67)** despite batting in the death overs.
2. **Volume & Consistency Leader (Virat Kohli):**
   - **Virat Kohli** leads IPL history through 2024 with **8,004 runs** at a **38.67 average** and **131.97 strike rate**, demonstrating sustained top-order availability across 252 matches and 244 innings.
3. **Elite Bowling Containment & Strike Efficiency (Jasprit Bumrah & Rashid Khan):**
   - **Jasprit Bumrah** (**165 wickets**, **22.51 average**, **6.98 economy**) and **Rashid Khan** (**149 wickets**, **21.82 average**, **6.82 economy**) both maintain career economy rates below **7.00 RPO** in an era where league-wide death-over run rates routinely exceed 10.00 RPO.
   - Rashid Khan additionally contributes high-impact lower-order hitting (**545 runs at a 156.16 strike rate** with 21 not-outs).
4. **Why Legal Ball & Extras Accounting Matters:**
   - Excluding **byes and leg-byes** from `bowler_runs_conceded` and excluding **wides/no-balls** from `bowler_legal_ball_flag` prevents artificial economy distortion for death bowlers.
   - Conversely, retaining **no-balls** in `batter_legal_ball_flag` while excluding **wides** aligns batter Strike Rate strictly with official IPL & Cricinfo methodology.
5. **Super Over Isolation & Tie-Aware Season Rankings:**
   - Flagging `is_super_over = 1` prevents Super Over cameos/wickets from inflating official career records while allowing analysts to inspect clutch Super Over performance separately.
   - Using `DENSE_RANK()` ensures tied Orange/Purple Cap contenders within a season receive identical rank badges without skipping subsequent rank positions.

---

## 2. Dynamic Insights Checklist (Populate After Full Kaggle Run)
Once you run `notebooks/ipl_data_cleaning.ipynb` and refresh Power BI against the full Kaggle dataset (`data/raw/`), record your dataset-specific observations below:
- **Highest Single-Season Run Tally:** *(Verify top `VW_SEASON_BATTING_LEADERS` row, e.g., Virat Kohli 2016 — 973 runs)*
- **Death-Over (`Overs 16–20`) Strike Rate Leaders:** *(Filter `VW_PHASE_PERFORMANCE` where `match_phase = 'Death'` and `phase_balls_faced >= 200`)*
- **Powerplay Economy Champions (`Overs 1–6`):** *(Filter `VW_PHASE_PERFORMANCE` where `match_phase = 'Powerplay'` and `phase_balls_bowled >= 300`)*
- **Franchise Consolidation Impact:** *(Compare pre- vs post-canonicalization totals for `Delhi Capitals` and `Punjab Kings`)*
