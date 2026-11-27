"""Unit tests for IPL cleaning and cricket KPI edge-case rules."""

from __future__ import annotations

from pathlib import Path

import pandas as pd

from src.cleaning import clean_ipl_data, normalize_season, normalize_team_name
from src.verify_5_players import compute_player_career_summary


SAMPLE_DIR = Path(__file__).resolve().parents[1] / "data" / "sample"


def test_season_and_team_normalization() -> None:
    assert normalize_season("2007/08") == 2008
    assert normalize_season("2020/21") == 2021
    assert normalize_season("2024") == 2024
    assert normalize_team_name("Delhi Daredevils") == "Delhi Capitals"
    assert normalize_team_name("Kings XI Punjab") == "Punjab Kings"
    assert normalize_team_name("Royal Challengers Bangalore") == "Royal Challengers Bengaluru"


def test_sample_edge_cases() -> None:
    matches = pd.read_csv(SAMPLE_DIR / "matches_sample.csv")
    deliveries = pd.read_csv(SAMPLE_DIR / "deliveries_sample.csv")
    tables, dq = clean_ipl_data(matches, deliveries)

    # 1. Missing ball imputed cleanly
    assert dq["missing_ball_count"] == 1
    fact_del = tables["fact_deliveries"]
    assert (fact_del["dq_ball_status"] == "IMPUTED_BALL").sum() == 1
    assert fact_del["ball_num"].isna().sum() == 0

    # 2. Career summary (excludes Super Over inning=3)
    summary = compute_player_career_summary(
        tables["dim_player"],
        tables["fact_batting_innings"],
        tables["fact_bowling_innings"],
    ).set_index("player_name")

    # Rohit Sharma: 4 + 0(wide) + 6 + 0(out) = 10 runs, 3 legal balls faced (wide excluded), 1 out -> avg 10.0, SR 333.33
    rg = summary.loc["Rohit Sharma"]
    assert rg["runs"] == 10
    assert rg["balls_faced"] == 3
    assert rg["outs"] == 1
    assert rg["not_outs"] == 0
    assert rg["batting_strike_rate"] == 333.33

    # Virat Kohli: 1 + 4 + 6 = 11 runs, 3 balls, 0 outs -> 1 not-out, avg is NA
    vk = summary.loc["Virat Kohli"]
    assert vk["runs"] == 11
    assert vk["not_outs"] == 1
    assert pd.isna(vk["batting_avg"])

    # MS Dhoni: 6 + 4 + 1 = 11 runs, not out (even though Bravo retired hurt and Jadeja run out)
    msd = summary.loc["MS Dhoni"]
    assert msd["runs"] == 11
    assert msd["not_outs"] == 1

    # DJ Bravo: appeared as non-striker and retired hurt -> 1 inning, 0 outs, 1 not out
    bravo = summary.loc["DJ Bravo"]
    assert bravo["batting_innings"] == 1
    assert bravo["outs"] == 0
    assert bravo["not_outs"] == 1

    # Rashid Khan: Super Over 6 runs excluded from official career batting; bowling 2 wickets, 1 run conceded, 3 balls
    rk = summary.loc["Rashid Khan"]
    assert rk["runs"] == 0  # appeared as non-striker in inning 2 (0 runs), super over 6 excluded
    assert rk["wickets"] == 2
    assert rk["runs_conceded"] == 1
    assert rk["legal_balls_bowled"] == 3

    # Jasprit Bumrah (normalized from JJ Bumrah): 1 + (4 + 1 noball) + (1 bye excluded from bowler runs) + 4 + 6 = 16 runs conceded, 4 legal balls (noball excluded)
    jb = summary.loc["Jasprit Bumrah"]
    assert jb["legal_balls_bowled"] == 4
    assert jb["runs_conceded"] == 16
    assert jb["wickets"] == 0
