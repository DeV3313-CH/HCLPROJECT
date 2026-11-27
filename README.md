# IPL & Cricket Player Performance Dashboard

An industry-grade **Sports & Entertainment Analytics** project built with **Python (ETL & Data Quality)**, **Oracle SQL (Star Schema, Views & Analytical Ranking)**, and **Power BI (Interactive Player Cards, Season Leaders, Drill-Downs & Player Comparison)**.

---

## Architecture & Pipeline

```text
Kaggle IPL CSVs (matches.csv, deliveries.csv)
        │
        ▼  Python ETL (src/cleaning.py)
  ├─ Canonicalize teams & player aliases
  ├─ Impute/flag missing balls & overs (dq_ball_status)
  ├─ Isolate Super Overs (is_super_over = 1)
  ├─ Enforce legal-ball & bowler-wicket rules
  └─ Export Star Schema CSVs (data/processed/)
        │
        ├──► Oracle Database (sql/oracle/)
        │      ├─ 01_ddl_star_schema.sql
        │      ├─ 02_load_instructions_and_staging.sql + SQL*Loader (.ctl)
        │      ├─ 03_views_batting_bowling.sql (DENSE_RANK, NULLIF safety)
        │      └─ 04_analytical_queries.sql (5-Player & DQ Audits)
        │
        └──► Power BI Desktop (powerbi/)
               ├─ IPL_Dashboard_Theme.json
               ├─ dax_measures.dax (Player Cards, Dense Rank, Player A vs B)
               ├─ power_query_m_scripts.pq
               └─ POWERBI_BUILD_GUIDE.md
```

---

## Industry-Grade Deliverables Map

| Deliverable | Location |
|---|---|
| **Problem Statement & KPI Definitions** | [`docs/problem_statement_and_kpis.md`](docs/problem_statement_and_kpis.md) |
| **ER / Star-Schema Diagram** | [`docs/star_schema_diagram.md`](docs/star_schema_diagram.md) |
| **Python Cleaning Script & Notebook** | [`src/cleaning.py`](src/cleaning.py), [`notebooks/ipl_data_cleaning.ipynb`](notebooks/ipl_data_cleaning.ipynb) |
| **5-Player Verification & Unit Tests** | [`src/verify_5_players.py`](src/verify_5_players.py), [`tests/test_cleaning.py`](tests/test_cleaning.py) |
| **Oracle SQL Scripts (DDL, Load, Views, Queries)** | [`sql/oracle/`](sql/oracle/) & [`sql/oracle/load/`](sql/oracle/load/) |
| **Power BI Assets & `.pbix` Build Guide** | [`powerbi/`](powerbi/) |
| **Data Quality Report & Generator** | [`docs/data_quality_report.md`](docs/data_quality_report.md), [`src/data_quality.py`](src/data_quality.py) |
| **Insights Summary** | [`docs/insights_summary.md`](docs/insights_summary.md) |

---

## Quickstart

### 1. Download the Kaggle IPL Dataset
1. Download the **IPL Complete Dataset (2008–2024)** from Kaggle (`matches.csv` and `deliveries.csv`).
2. Place both files inside `data/raw/`:
   - `data/raw/matches.csv`
   - `data/raw/deliveries.csv`

### 2. Set Up Python & Run Cleaning + Verification
```bash
python -m venv .venv
# Windows PowerShell:
.venv\Scripts\Activate.ps1
pip install -r requirements.txt

# Run unit tests on edge-case fixture (not-outs, missing balls, super overs, extras)
pytest -v

# Clean full Kaggle dataset -> data/processed/
python -m src.cleaning --matches data/raw/matches.csv --deliveries data/raw/deliveries.csv --output-dir data/processed

# Generate live Data Quality audit report
python -m src.data_quality --matches data/raw/matches.csv --deliveries data/raw/deliveries.csv --output docs/data_quality_report_live.md

# Verify 5 sample players against official IPL benchmarks
python -m src.verify_5_players --processed-dir data/processed --max-season 2024
```

### 3. Deploy Oracle Star Schema & Analytical Views
Execute the scripts in [`sql/oracle/`](sql/oracle/) in order via SQL*Plus, SQLcl, or Oracle SQL Developer:
1. Run `sql/oracle/01_ddl_star_schema.sql` to create dimensions, facts, indexes, and `DQ_AUDIT_LOG`.
2. Load `data/processed/*.csv` using SQL*Loader (`sqlldr ... control=sql/oracle/load/<table_name>.ctl`) or SQL Developer Import Wizard.
3. Run `sql/oracle/02_load_instructions_and_staging.sql` to seed official 5-player benchmarks and log post-load DQ checks.
4. Run `sql/oracle/03_views_batting_bowling.sql` and `sql/oracle/04_analytical_queries.sql`.

### 4. Build & Save the Power BI Dashboard (`.pbix`)
Power BI `.pbix` files are compiled desktop binaries. Follow [`powerbi/POWERBI_BUILD_GUIDE.md`](powerbi/POWERBI_BUILD_GUIDE.md) using:
- [`powerbi/power_query_m_scripts.pq`](powerbi/power_query_m_scripts.pq)
- [`powerbi/IPL_Dashboard_Theme.json`](powerbi/IPL_Dashboard_Theme.json)
- [`powerbi/dax_measures.dax`](powerbi/dax_measures.dax)

Save your workbook as `powerbi/IPL_Player_Performance_Dashboard.pbix`.

### 5. Push to GitHub
This folder is initialized as a local Git repository. To publish to GitHub:
```bash
git remote add origin https://github.com/<your-username>/ipl-player-performance-dashboard.git
git branch -M main
git push -u origin main
```
*(Or with GitHub CLI: `gh repo create ipl-player-performance-dashboard --public --source=. --push`)*
