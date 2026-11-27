"""
5-Player Official IPL Stats Verification Script
=============================================
Validates cleaned Star Schema tables against official IPL career benchmarks for:
  1. Virat Kohli
  2. Rohit Sharma
  3. MS Dhoni
  4. Jasprit Bumrah
  5. Rashid Khan
"""

from __future__ import annotations

import argparse
from pathlib import Path

import pandas as pd


def _safe_ratio(numerator: pd.Series, denominator: pd.Series, scale: float = 1.0) -> pd.Series:
    """Divide numerator by denominator safely, returning NaN where denominator is 0."""
    denom_clean = denominator.astype(float).where(denominator != 0)
    return ((numerator.astype(float) / denom_clean) * scale).round(2)


def compute_player_career_summary(
    dim_player: pd.DataFrame,
    fact_bat: pd.DataFrame,
    fact_bowl: pd.DataFrame,
    dim_season: pd.DataFrame | None = None,
    max_season: int | None = None,
) -> pd.DataFrame:
    """Compute official IPL career batting & bowling totals (excluding Super Overs)."""
    bat = fact_bat[fact_bat["is_super_over"] == 0].copy()
    bowl = fact_bowl[fact_bowl["is_super_over"] == 0].copy()

    if max_season is not None and dim_season is not None:
        valid_seasons = set(dim_season[dim_season["season_year"] <= max_season]["season_id"])
        bat = bat[bat["season_id"].isin(valid_seasons)]
        bowl = bowl[bowl["season_id"].isin(valid_seasons)]

    bat_career = (
        bat.groupby("player_id", as_index=False)
        .agg(
            batting_innings=("bat_inning_id", "count"),
            runs=("runs_scored", "sum"),
            balls_faced=("balls_faced", "sum"),
            outs=("is_out", "sum"),
            not_outs=("is_not_out", "sum"),
        )
    )
    bat_career["batting_avg"] = _safe_ratio(bat_career["runs"], bat_career["outs"])
    bat_career["batting_strike_rate"] = _safe_ratio(bat_career["runs"], bat_career["balls_faced"], scale=100.0)

    bowl_career = (
        bowl.groupby("player_id", as_index=False)
        .agg(
            bowling_innings=("bowl_inning_id", "count"),
            legal_balls_bowled=("legal_balls_bowled", "sum"),
            runs_conceded=("runs_conceded", "sum"),
            wickets=("wickets_taken", "sum"),
        )
    )
    bowl_career["bowling_avg"] = _safe_ratio(bowl_career["runs_conceded"], bowl_career["wickets"])
    bowl_career["economy_rate"] = _safe_ratio(bowl_career["runs_conceded"], bowl_career["legal_balls_bowled"] / 6.0)

    merged = dim_player.merge(bat_career, on="player_id", how="left").merge(bowl_career, on="player_id", how="left")
    return merged


def verify_against_reference(
    processed_dir: Path,
    reference_csv: Path,
    max_season: int | None = 2024,
) -> pd.DataFrame:
    """Compare computed 5-player metrics against official benchmark CSV."""
    dim_player = pd.read_csv(processed_dir / "dim_player.csv")
    dim_season = pd.read_csv(processed_dir / "dim_season.csv")
    fact_bat = pd.read_csv(processed_dir / "fact_batting_innings.csv")
    fact_bowl = pd.read_csv(processed_dir / "fact_bowling_innings.csv")
    ref = pd.read_csv(reference_csv)

    computed = compute_player_career_summary(
        dim_player=dim_player,
        fact_bat=fact_bat,
        fact_bowl=fact_bowl,
        dim_season=dim_season,
        max_season=max_season,
    )

    report = ref.merge(
        computed,
        left_on="player_canonical",
        right_on="player_name",
        how="left",
        suffixes=("_official", "_computed"),
    )

    report["runs_diff"] = report["runs_computed"] - report["runs_official"]
    report["not_outs_diff"] = report["not_outs_computed"] - report["not_outs_official"]
    report["wickets_diff"] = report["wickets_computed"] - report["wickets_official"]
    report["bat_avg_diff"] = (report["batting_avg_computed"] - report["batting_avg_official"]).round(2)
    report["bat_sr_diff"] = (report["batting_strike_rate_computed"] - report["batting_strike_rate_official"]).round(2)
    report["econ_diff"] = (report["economy_rate_computed"] - report["economy_rate_official"]).round(2)
    return report


def main() -> None:
    parser = argparse.ArgumentParser(description="Verify 5 sample IPL players against official stats.")
    parser.add_argument("--processed-dir", type=Path, default=Path("data/processed"))
    parser.add_argument("--reference", type=Path, default=Path("data/reference/official_ipl_stats_5_players.csv"))
    parser.add_argument("--max-season", type=int, default=2024)
    args = parser.parse_args()

    report = verify_against_reference(args.processed_dir, args.reference, max_season=args.max_season)
    cols = [
        "player_canonical",
        "runs_official",
        "runs_computed",
        "runs_diff",
        "not_outs_official",
        "not_outs_computed",
        "batting_avg_official",
        "batting_avg_computed",
        "batting_strike_rate_official",
        "batting_strike_rate_computed",
        "wickets_official",
        "wickets_computed",
        "economy_rate_official",
        "economy_rate_computed",
    ]
    print(report[cols].to_string(index=False))


if __name__ == "__main__":
    main()
