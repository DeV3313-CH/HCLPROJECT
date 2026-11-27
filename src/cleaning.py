"""
IPL Ball-by-Ball & Match Data Cleaning Pipeline
================================================
Transforms raw Kaggle IPL datasets (`matches.csv` and `deliveries.csv`) into
Oracle-ready Star Schema tables while handling official cricket scoring edge cases:
  1. Not-out innings vs dismissals (retired hurt != out; retired out == out; non-striker appearances)
  2. Missing / null / out-of-range ball & over values
  3. Legal delivery flags (wides excluded from batter balls faced; wides+noballs excluded from bowler balls)
  4. Bowler wicket attribution (excluding run out, retired hurt, retired out, obstructing the field)
  5. Super Over isolation (`is_super_over = 1` flagged and excluded from standard career totals)
  6. Franchise rebranding & player alias normalization
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd


TEAM_CANONICAL_MAP: dict[str, tuple[str, str]] = {
    "Royal Challengers Bangalore": ("Royal Challengers Bengaluru", "RCB"),
    "Royal Challengers Bengaluru": ("Royal Challengers Bengaluru", "RCB"),
    "Delhi Daredevils": ("Delhi Capitals", "DC"),
    "Delhi Capitals": ("Delhi Capitals", "DC"),
    "Kings XI Punjab": ("Punjab Kings", "PBKS"),
    "Punjab Kings": ("Punjab Kings", "PBKS"),
    "Rising Pune Supergiants": ("Rising Pune Supergiant", "RPS"),
    "Rising Pune Supergiant": ("Rising Pune Supergiant", "RPS"),
    "Chennai Super Kings": ("Chennai Super Kings", "CSK"),
    "Mumbai Indians": ("Mumbai Indians", "MI"),
    "Kolkata Knight Riders": ("Kolkata Knight Riders", "KKR"),
    "Rajasthan Royals": ("Rajasthan Royals", "RR"),
    "Sunrisers Hyderabad": ("Sunrisers Hyderabad", "SRH"),
    "Deccan Chargers": ("Deccan Chargers", "DCH"),
    "Gujarat Titans": ("Gujarat Titans", "GT"),
    "Lucknow Super Giants": ("Lucknow Super Giants", "LSG"),
    "Gujarat Lions": ("Gujarat Lions", "GL"),
    "Pune Warriors": ("Pune Warriors India", "PWI"),
    "Pune Warriors India": ("Pune Warriors India", "PWI"),
    "Kochi Tuskers Kerala": ("Kochi Tuskers Kerala", "KTK"),
}

PLAYER_ALIAS_MAP: dict[str, str] = {
    "V Kohli": "Virat Kohli",
    "Virat Kohli": "Virat Kohli",
    "RG Sharma": "Rohit Sharma",
    "Rohit Sharma": "Rohit Sharma",
    "MS Dhoni": "MS Dhoni",
    "JJ Bumrah": "Jasprit Bumrah",
    "Jasprit Bumrah": "Jasprit Bumrah",
    "Rashid Khan": "Rashid Khan",
}

VERIFIED_SAMPLE_PLAYERS: set[str] = {
    "Virat Kohli",
    "Rohit Sharma",
    "MS Dhoni",
    "Jasprit Bumrah",
    "Rashid Khan",
}

BOWLER_WICKET_KINDS: set[str] = {
    "caught",
    "bowled",
    "lbw",
    "stumped",
    "caught and bowled",
    "hit wicket",
}

NON_OUT_DISMISSAL_KINDS: set[str] = {
    "retired hurt",
    "retired not out",
}


def normalize_season(val: Any) -> int:
    """Normalize Kaggle season strings like '2007/08', '2020/21', or '2024' to integer year."""
    if pd.isna(val):
        return -1
    s = str(val).strip()
    if "/" in s:
        left, right = s.split("/", 1)
        if len(right) == 2 and left.isdigit():
            century = left[:2]
            return int(f"{century}{right}")
        if right.isdigit():
            return int(right)
    # Extract 4-digit year if formatted like 'IPL-2019'
    digits = "".join(ch for ch in s if ch.isdigit())
    return int(digits[:4]) if len(digits) >= 4 else -1


def normalize_team_name(name: Any) -> str | None:
    """Map historical franchise aliases to canonical team names."""
    if pd.isna(name) or str(name).strip() == "":
        return None
    clean = str(name).strip()
    return TEAM_CANONICAL_MAP.get(clean, (clean, ""))[0]


def get_team_short_code(canonical_name: str) -> str:
    """Return short code for a canonical team name."""
    for _, (canon, code) in TEAM_CANONICAL_MAP.items():
        if canon == canonical_name and code:
            return code
    words = [w[0].upper() for w in canonical_name.split() if w]
    return "".join(words[:4]) if words else "UNK"


def normalize_player_name(name: Any) -> str | None:
    """Standardize whitespace and known Cricsheet/Kaggle aliases for sample players."""
    if pd.isna(name) or str(name).strip() == "":
        return None
    clean = " ".join(str(name).strip().split())
    return PLAYER_ALIAS_MAP.get(clean, clean)


def standardize_columns(matches: pd.DataFrame, deliveries: pd.DataFrame) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Support both older ('batsman', 'id') and newer ('batter', 'match_id') Kaggle column schemas."""
    m = matches.copy()
    d = deliveries.copy()

    m.columns = [c.strip().lower() for c in m.columns]
    d.columns = [c.strip().lower() for c in d.columns]

    if "match_id" in m.columns and "id" not in m.columns:
        m = m.rename(columns={"match_id": "id"})

    if "batsman" in d.columns and "batter" not in d.columns:
        d = d.rename(columns={"batsman": "batter"})

    if "extras_type" in d.columns and "wide_runs" not in d.columns:
        # Handle Cricsheet 2024 schema variant where extras_type + extra_runs appear instead of split columns
        extras_type = d["extras_type"].fillna("").astype(str).str.lower()
        extra_runs = pd.to_numeric(d.get("extra_runs", 0), errors="coerce").fillna(0).astype(int)
        d["wide_runs"] = np.where(extras_type == "wides", extra_runs, 0)
        d["bye_runs"] = np.where(extras_type == "byes", extra_runs, 0)
        d["legbye_runs"] = np.where(extras_type == "legbyes", extra_runs, 0)
        d["noball_runs"] = np.where(extras_type == "noballs", extra_runs, 0)
        d["penalty_runs"] = np.where(extras_type == "penalty", extra_runs, 0)

    required_numeric_cols = [
        "inning",
        "wide_runs",
        "bye_runs",
        "legbye_runs",
        "noball_runs",
        "penalty_runs",
        "batsman_runs",
        "extra_runs",
        "total_runs",
    ]
    for col in required_numeric_cols:
        if col not in d.columns:
            d[col] = 0
        d[col] = pd.to_numeric(d[col], errors="coerce").fillna(0).astype(int)

    if "is_super_over" not in d.columns:
        d["is_super_over"] = np.where(d["inning"] > 2, 1, 0)
    else:
        d["is_super_over"] = pd.to_numeric(d["is_super_over"], errors="coerce").fillna(0).astype(int)
        d.loc[d["inning"] > 2, "is_super_over"] = 1

    return m, d


def repair_missing_balls_and_overs(deliveries: pd.DataFrame) -> tuple[pd.DataFrame, dict[str, int]]:
    """
    Detect, log, and deterministically repair missing `ball` or anomalous `over` fields.
    Preserves original row order within each (match_id, inning, over).
    """
    d = deliveries.copy()
    d["over_raw_null"] = d["over"].isna()
    d["ball_raw_null"] = d["ball"].isna()

    missing_over_count = int(d["over_raw_null"].sum())
    missing_ball_count = int(d["ball_raw_null"].sum())

    # Coerce numeric over/ball
    d["over_num"] = pd.to_numeric(d["over"], errors="coerce")
    d["ball_num"] = pd.to_numeric(d["ball"], errors="coerce")

    # Forward-fill missing over within same match & inning if rare gap exists
    d["over_num"] = d.groupby(["match_id", "inning"])["over_num"].ffill().bfill().fillna(0).astype(int)

    # Flag out-of-range overs for standard innings (IPL standard: 0..19)
    out_of_range_over = int(((d["is_super_over"] == 0) & ((d["over_num"] < 0) | (d["over_num"] > 19))).sum())

    # Impute missing ball numbers sequentially within (match_id, inning, over_num)
    seq_in_over = d.groupby(["match_id", "inning", "over_num"]).cumcount() + 1
    d["dq_ball_status"] = "OK"
    d.loc[d["over_raw_null"], "dq_ball_status"] = "IMPUTED_OVER"
    d.loc[d["ball_raw_null"], "dq_ball_status"] = np.where(
        d.loc[d["ball_raw_null"], "dq_ball_status"] == "OK",
        "IMPUTED_BALL",
        "IMPUTED_OVER_AND_BALL",
    )
    d.loc[(d["is_super_over"] == 0) & ((d["over_num"] < 0) | (d["over_num"] > 19)), "dq_ball_status"] = "ANOMALY_OVER_RANGE"

    d["ball_num"] = d["ball_num"].fillna(seq_in_over).astype(int)

    # Detect duplicate exact delivery coordinates (excluding imputed or extra-ball collisions where needed)
    dup_mask = d.duplicated(subset=["match_id", "inning", "over_num", "ball_num", "batter", "bowler"], keep=False)
    duplicate_coord_count = int(dup_mask.sum())

    stats = {
        "missing_over_count": missing_over_count,
        "missing_ball_count": missing_ball_count,
        "out_of_range_over_count": out_of_range_over,
        "duplicate_delivery_coord_count": duplicate_coord_count,
    }
    return d, stats


def assign_match_phase(over_series: pd.Series, is_super_over: pd.Series) -> pd.Series:
    """Classify deliveries into Powerplay (0-5), Middle (6-14), Death (15-19), or Super Over."""
    conditions = [
        is_super_over == 1,
        over_series.between(0, 5),
        over_series.between(6, 14),
        over_series >= 15,
    ]
    choices = ["Super Over", "Powerplay", "Middle", "Death"]
    return pd.Series(np.select(conditions, choices, default="Unknown"), index=over_series.index)


def clean_ipl_data(
    matches_df: pd.DataFrame,
    deliveries_df: pd.DataFrame,
) -> tuple[dict[str, pd.DataFrame], dict[str, Any]]:
    """
    Execute full cleaning and star-schema construction.
    Returns (tables_dict, dq_metrics_dict).
    """
    m, d = standardize_columns(matches_df, deliveries_df)

    # Normalize matches
    m["season_year"] = m["season"].apply(normalize_season)
    m["match_date"] = pd.to_datetime(m["date"], errors="coerce")
    for col in ["team1", "team2", "toss_winner", "winner"]:
        if col in m.columns:
            m[f"{col}_clean"] = m[col].apply(normalize_team_name)
    m["player_of_match_clean"] = m.get("player_of_match", pd.Series(dtype=str)).apply(normalize_player_name)
    m["venue_clean"] = m.get("venue", pd.Series(dtype=str)).fillna("Unknown Venue").astype(str).str.strip()
    m["city_clean"] = m.get("city", pd.Series(dtype=str)).fillna("Unknown City").astype(str).str.strip()
    m["dl_applied"] = pd.to_numeric(m.get("dl_applied", 0), errors="coerce").fillna(0).astype(int)
    m["win_by_runs"] = pd.to_numeric(m.get("win_by_runs", 0), errors="coerce").fillna(0).astype(int)
    m["win_by_wickets"] = pd.to_numeric(m.get("win_by_wickets", 0), errors="coerce").fillna(0).astype(int)

    # Normalize deliveries players & teams
    d["batting_team_clean"] = d["batting_team"].apply(normalize_team_name)
    d["bowling_team_clean"] = d["bowling_team"].apply(normalize_team_name)
    for pcol in ["batter", "non_striker", "bowler", "player_dismissed", "fielder"]:
        if pcol in d.columns:
            d[f"{pcol}_clean"] = d[pcol].apply(normalize_player_name)
        else:
            d[f"{pcol}_clean"] = None

    d["dismissal_kind_clean"] = (
        d.get("dismissal_kind", pd.Series(dtype=str))
        .fillna("")
        .astype(str)
        .str.strip()
        .str.lower()
        .replace({"": None})
    )

    # Repair missing balls / overs
    d, ball_dq = repair_missing_balls_and_overs(d)
    d["match_phase"] = assign_match_phase(d["over_num"], d["is_super_over"])

    # Official cricket flags
    d["batter_legal_ball_flag"] = np.where(d["wide_runs"] == 0, 1, 0)
    d["bowler_legal_ball_flag"] = np.where((d["wide_runs"] == 0) & (d["noball_runs"] == 0), 1, 0)
    d["bowler_runs_conceded"] = d["batsman_runs"] + d["wide_runs"] + d["noball_runs"]
    d["is_wicket"] = np.where(d["player_dismissed_clean"].notna(), 1, 0)
    d["is_batter_out"] = np.where(
        (d["player_dismissed_clean"].notna()) & (~d["dismissal_kind_clean"].isin(NON_OUT_DISMISSAL_KINDS)),
        1,
        0,
    )
    d["is_bowler_wicket"] = np.where(
        (d["player_dismissed_clean"].notna()) & (d["dismissal_kind_clean"].isin(BOWLER_WICKET_KINDS)),
        1,
        0,
    )
    d["is_dot_ball"] = np.where((d["bowler_legal_ball_flag"] == 1) & (d["total_runs"] == 0), 1, 0)

    # Build Dimension Tables
    seasons = sorted([int(y) for y in m["season_year"].unique() if y > 0])
    dim_season = pd.DataFrame(
        {"season_id": range(1, len(seasons) + 1), "season_label": [str(y) for y in seasons], "season_year": seasons}
    )
    season_id_map = dict(zip(dim_season["season_year"], dim_season["season_id"]))

    team_names = sorted(
        {
            t
            for col in ["team1_clean", "team2_clean", "toss_winner_clean", "winner_clean"]
            for t in m[col].dropna().unique()
        }
        | set(d["batting_team_clean"].dropna().unique())
        | set(d["bowling_team_clean"].dropna().unique())
    )
    dim_team = pd.DataFrame(
        {
            "team_id": range(1, len(team_names) + 1),
            "canonical_name": team_names,
            "short_code": [get_team_short_code(t) for t in team_names],
        }
    )
    team_id_map = dict(zip(dim_team["canonical_name"], dim_team["team_id"]))

    venues_df = m[["venue_clean", "city_clean"]].drop_duplicates().sort_values(["venue_clean", "city_clean"]).reset_index(drop=True)
    dim_venue = pd.DataFrame(
        {
            "venue_id": range(1, len(venues_df) + 1),
            "venue_name": venues_df["venue_clean"],
            "city": venues_df["city_clean"],
        }
    )
    venue_id_map = {
        (row.venue_name, row.city): row.venue_id for row in dim_venue.itertuples(index=False)
    }

    player_names = sorted(
        set(d["batter_clean"].dropna().unique())
        | set(d["non_striker_clean"].dropna().unique())
        | set(d["bowler_clean"].dropna().unique())
        | set(d["player_dismissed_clean"].dropna().unique())
        | set(d["fielder_clean"].dropna().unique())
        | set(m["player_of_match_clean"].dropna().unique())
    )
    dim_player = pd.DataFrame(
        {
            "player_id": range(1, len(player_names) + 1),
            "player_name": player_names,
            "is_verified_sample": ["Y" if p in VERIFIED_SAMPLE_PLAYERS else "N" for p in player_names],
        }
    )
    player_id_map = dict(zip(dim_player["player_name"], dim_player["player_id"]))

    dim_match = pd.DataFrame(
        {
            "match_id": m["id"].astype(int),
            "season_id": m["season_year"].map(season_id_map),
            "venue_id": [venue_id_map.get((v, c)) for v, c in zip(m["venue_clean"], m["city_clean"])],
            "match_date": m["match_date"].dt.strftime("%Y-%m-%d"),
            "team1_id": m["team1_clean"].map(team_id_map),
            "team2_id": m["team2_clean"].map(team_id_map),
            "toss_winner_id": m["toss_winner_clean"].map(team_id_map),
            "toss_decision": m.get("toss_decision", pd.Series(dtype=str)).fillna("unknown").astype(str).str.lower(),
            "result_type": m.get("result", pd.Series(dtype=str)).fillna("normal").astype(str).str.lower(),
            "dl_applied": m["dl_applied"],
            "winner_id": m["winner_clean"].map(team_id_map),
            "win_by_runs": m["win_by_runs"],
            "win_by_wickets": m["win_by_wickets"],
            "player_of_match_id": m["player_of_match_clean"].map(player_id_map),
        }
    )

    # Build FACT_DELIVERIES
    d = d.reset_index(drop=True)
    fact_deliveries = pd.DataFrame(
        {
            "delivery_id": range(1, len(d) + 1),
            "match_id": d["match_id"].astype(int),
            "inning": d["inning"],
            "batting_team_id": d["batting_team_clean"].map(team_id_map),
            "bowling_team_id": d["bowling_team_clean"].map(team_id_map),
            "over_num": d["over_num"],
            "ball_num": d["ball_num"],
            "batter_legal_ball_flag": d["batter_legal_ball_flag"],
            "bowler_legal_ball_flag": d["bowler_legal_ball_flag"],
            "match_phase": d["match_phase"],
            "batter_id": d["batter_clean"].map(player_id_map),
            "non_striker_id": d["non_striker_clean"].map(player_id_map),
            "bowler_id": d["bowler_clean"].map(player_id_map),
            "is_super_over": d["is_super_over"],
            "batsman_runs": d["batsman_runs"],
            "wide_runs": d["wide_runs"],
            "bye_runs": d["bye_runs"],
            "legbye_runs": d["legbye_runs"],
            "noball_runs": d["noball_runs"],
            "penalty_runs": d["penalty_runs"],
            "extra_runs": d["extra_runs"],
            "total_runs": d["total_runs"],
            "bowler_runs_conceded": d["bowler_runs_conceded"],
            "is_wicket": d["is_wicket"],
            "is_batter_out": d["is_batter_out"],
            "is_bowler_wicket": d["is_bowler_wicket"],
            "is_dot_ball": d["is_dot_ball"],
            "player_dismissed_id": d["player_dismissed_clean"].map(player_id_map),
            "dismissal_kind": d["dismissal_kind_clean"],
            "fielder_id": d["fielder_clean"].map(player_id_map),
            "dq_ball_status": d["dq_ball_status"],
        }
    )

    # Build FACT_BATTING_INNINGS (captures non-strikers who faced 0 balls + accurate Not-Outs!)
    match_season_map = dict(zip(dim_match["match_id"], dim_match["season_id"]))
    fact_batting_innings = build_fact_batting_innings(d, player_id_map, team_id_map, match_season_map)
    fact_bowling_innings = build_fact_bowling_innings(d, player_id_map, team_id_map, match_season_map)

    dq_metrics = {
        "total_matches": int(len(dim_match)),
        "total_deliveries": int(len(fact_deliveries)),
        "super_over_deliveries": int((fact_deliveries["is_super_over"] == 1).sum()),
        "retired_hurt_events": int((d["dismissal_kind_clean"] == "retired hurt").sum()),
        "run_out_events": int((d["dismissal_kind_clean"] == "run out").sum()),
        "wide_deliveries": int((d["wide_runs"] > 0).sum()),
        "noball_deliveries": int((d["noball_runs"] > 0).sum()),
        "orphan_match_deliveries": int((~fact_deliveries["match_id"].isin(dim_match["match_id"])).sum()),
        **ball_dq,
    }

    tables = {
        "dim_season": dim_season,
        "dim_team": dim_team,
        "dim_venue": dim_venue,
        "dim_player": dim_player,
        "dim_match": dim_match,
        "fact_deliveries": fact_deliveries,
        "fact_batting_innings": fact_batting_innings,
        "fact_bowling_innings": fact_bowling_innings,
    }
    return tables, dq_metrics


def build_fact_batting_innings(
    d: pd.DataFrame,
    player_id_map: dict[str, int],
    team_id_map: dict[str, int],
    match_season_map: dict[int, int],
) -> pd.DataFrame:
    """Aggregate batting performance at (match_id, inning, player) grain, including 0-ball non-strikers."""
    # All crease appearances (batter + non_striker)
    strikers = d[["match_id", "inning", "batter_clean", "batting_team_clean", "bowling_team_clean", "is_super_over"]].rename(
        columns={"batter_clean": "player_name"}
    )
    non_strikers = d[["match_id", "inning", "non_striker_clean", "batting_team_clean", "bowling_team_clean", "is_super_over"]].rename(
        columns={"non_striker_clean": "player_name"}
    )
    appearances = (
        pd.concat([strikers, non_strikers], ignore_index=True)
        .dropna(subset=["player_name"])
        .drop_duplicates(subset=["match_id", "inning", "player_name"])
    )

    # Batting deliveries metrics per (match_id, inning, batter)
    d_bat = d.assign(
        is_four=(d["batsman_runs"] == 4).astype(int),
        is_six=(d["batsman_runs"] == 6).astype(int),
    )
    bat_agg = (
        d_bat.groupby(["match_id", "inning", "batter_clean"], as_index=False)
        .agg(
            runs_scored=("batsman_runs", "sum"),
            balls_faced=("batter_legal_ball_flag", "sum"),
            fours=("is_four", "sum"),
            sixes=("is_six", "sum"),
        )
        .rename(columns={"batter_clean": "player_name"})
    )

    # Dismissal per (match_id, inning, player_dismissed)
    dismissals = (
        d[d["player_dismissed_clean"].notna()]
        .groupby(["match_id", "inning", "player_dismissed_clean"], as_index=False)
        .agg(
            is_out=("is_batter_out", "max"),
            dismissal_kind=("dismissal_kind_clean", "first"),
        )
        .rename(columns={"player_dismissed_clean": "player_name"})
    )

    merged = (
        appearances.merge(bat_agg, on=["match_id", "inning", "player_name"], how="left")
        .merge(dismissals, on=["match_id", "inning", "player_name"], how="left")
    )
    for col in ["runs_scored", "balls_faced", "fours", "sixes", "is_out"]:
        merged[col] = merged[col].fillna(0).astype(int)
    merged["is_not_out"] = np.where(merged["is_out"] == 0, 1, 0)

    merged = merged.sort_values(["match_id", "inning", "player_name"]).reset_index(drop=True)
    return pd.DataFrame(
        {
            "bat_inning_id": range(1, len(merged) + 1),
            "match_id": merged["match_id"].astype(int),
            "season_id": merged["match_id"].map(match_season_map),
            "inning": merged["inning"].astype(int),
            "player_id": merged["player_name"].map(player_id_map),
            "batting_team_id": merged["batting_team_clean"].map(team_id_map),
            "bowling_team_id": merged["bowling_team_clean"].map(team_id_map),
            "runs_scored": merged["runs_scored"],
            "balls_faced": merged["balls_faced"],
            "fours": merged["fours"],
            "sixes": merged["sixes"],
            "is_out": merged["is_out"],
            "is_not_out": merged["is_not_out"],
            "dismissal_kind": merged["dismissal_kind"],
            "is_super_over": merged["is_super_over"].astype(int),
        }
    )


def build_fact_bowling_innings(
    d: pd.DataFrame,
    player_id_map: dict[str, int],
    team_id_map: dict[str, int],
    match_season_map: dict[int, int],
) -> pd.DataFrame:
    """Aggregate bowling performance at (match_id, inning, bowler) grain."""
    d_bowl = d.assign(
        is_wide=(d["wide_runs"] > 0).astype(int),
        is_noball=(d["noball_runs"] > 0).astype(int),
    )
    bowl_agg = (
        d_bowl.groupby(
            ["match_id", "inning", "bowler_clean", "bowling_team_clean", "batting_team_clean", "is_super_over"],
            as_index=False,
        )
        .agg(
            legal_balls_bowled=("bowler_legal_ball_flag", "sum"),
            runs_conceded=("bowler_runs_conceded", "sum"),
            wickets_taken=("is_bowler_wicket", "sum"),
            dot_balls=("is_dot_ball", "sum"),
            wides_conceded=("is_wide", "sum"),
            noballs_conceded=("is_noball", "sum"),
        )
        .sort_values(["match_id", "inning", "bowler_clean"])
        .reset_index(drop=True)
    )

    return pd.DataFrame(
        {
            "bowl_inning_id": range(1, len(bowl_agg) + 1),
            "match_id": bowl_agg["match_id"].astype(int),
            "season_id": bowl_agg["match_id"].map(match_season_map),
            "inning": bowl_agg["inning"].astype(int),
            "player_id": bowl_agg["bowler_clean"].map(player_id_map),
            "bowling_team_id": bowl_agg["bowling_team_clean"].map(team_id_map),
            "batting_team_id": bowl_agg["batting_team_clean"].map(team_id_map),
            "legal_balls_bowled": bowl_agg["legal_balls_bowled"].astype(int),
            "runs_conceded": bowl_agg["runs_conceded"].astype(int),
            "wickets_taken": bowl_agg["wickets_taken"].astype(int),
            "dot_balls": bowl_agg["dot_balls"].astype(int),
            "wides_conceded": bowl_agg["wides_conceded"].astype(int),
            "noballs_conceded": bowl_agg["noballs_conceded"].astype(int),
            "is_super_over": bowl_agg["is_super_over"].astype(int),
        }
    )


def save_cleaned_tables(tables: dict[str, pd.DataFrame], output_dir: Path) -> None:
    """Persist cleaned star-schema CSV files ready for Oracle SQL loading and Power BI."""
    output_dir.mkdir(parents=True, exist_ok=True)
    for name, df in tables.items():
        df.to_csv(output_dir / f"{name}.csv", index=False)


def main() -> None:
    parser = argparse.ArgumentParser(description="Clean IPL Kaggle CSVs into Star Schema tables.")
    parser.add_argument("--matches", type=Path, default=Path("data/raw/matches.csv"))
    parser.add_argument("--deliveries", type=Path, default=Path("data/raw/deliveries.csv"))
    parser.add_argument("--output-dir", type=Path, default=Path("data/processed"))
    args = parser.parse_args()

    if not args.matches.exists() or not args.deliveries.exists():
        raise FileNotFoundError(
            f"Raw IPL CSVs not found at {args.matches} and {args.deliveries}. "
            "Download matches.csv and deliveries.csv from Kaggle or run with --matches data/sample/matches_sample.csv."
        )

    matches_df = pd.read_csv(args.matches)
    deliveries_df = pd.read_csv(args.deliveries)
    tables, dq_metrics = clean_ipl_data(matches_df, deliveries_df)
    save_cleaned_tables(tables, args.output_dir)

    print("Cleaned Star Schema tables saved to:", args.output_dir.resolve())
    for k, v in dq_metrics.items():
        print(f"  {k}: {v}")


if __name__ == "__main__":
    main()
