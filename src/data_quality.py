"""
Data Quality Report Generator
=============================
Generates a Markdown audit report from `clean_ipl_data()` DQ metrics and tables.
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import Any

import pandas as pd

from src.cleaning import clean_ipl_data


def generate_dq_report_markdown(dq_metrics: dict[str, Any], tables: dict[str, pd.DataFrame]) -> str:
    """Render a detailed Markdown data-quality audit report."""
    fact_del = tables["fact_deliveries"]
    ball_status_counts = fact_del["dq_ball_status"].value_counts().to_dict()

    lines = [
        "# IPL Data Quality Audit Report",
        "",
        "## 1. Ingestion Summary",
        f"- **Matches Loaded (`DIM_MATCH`):** {dq_metrics['total_matches']:,}",
        f"- **Deliveries Loaded (`FACT_DELIVERIES`):** {dq_metrics['total_deliveries']:,}",
        f"- **Players Indexed (`DIM_PLAYER`):** {len(tables['dim_player']):,}",
        f"- **Canonical Teams (`DIM_TEAM`):** {len(tables['dim_team']):,}",
        f"- **Seasons Covered (`DIM_SEASON`):** {len(tables['dim_season']):,}",
        "",
        "## 2. Edge-Case & Anomaly Audit",
        "| Check ID | Rule / Edge Case | Count Observed | Resolution Applied |",
        "|----------|------------------|----------------|--------------------|",
        f"| DQ-01 | Missing `ball` values | {dq_metrics['missing_ball_count']:,} | Imputed sequentially within `(match_id, inning, over_num)` and flagged `IMPUTED_BALL` |",
        f"| DQ-02 | Missing `over` values | {dq_metrics['missing_over_count']:,} | Forward-filled within `(match_id, inning)` and flagged `IMPUTED_OVER` |",
        f"| DQ-03 | Out-of-range overs (`<0` or `>19` non-Super-Over) | {dq_metrics['out_of_range_over_count']:,} | Flagged `ANOMALY_OVER_RANGE` for quarantine review |",
        f"| DQ-04 | Duplicate `(match_id, inning, over, ball, batter, bowler)` coordinates | {dq_metrics['duplicate_delivery_coord_count']:,} | Audited; extra-ball re-deliveries retained with distinct `delivery_id` |",
        f"| DQ-05 | Super Over deliveries (`is_super_over = 1`) | {dq_metrics['super_over_deliveries']:,} | Flagged and excluded from official career/season views by default |",
        f"| DQ-06 | `retired hurt` dismissals | {dq_metrics['retired_hurt_events']:,} | Excluded from `is_batter_out` so player retains Not-Out status |",
        f"| DQ-07 | `run out` dismissals | {dq_metrics['run_out_events']:,} | Excluded from `is_bowler_wicket` so bowler is not falsely credited |",
        f"| DQ-08 | Wide deliveries (`wide_runs > 0`) | {dq_metrics['wide_deliveries']:,} | Excluded from both `batter_legal_ball_flag` and `bowler_legal_ball_flag` |",
        f"| DQ-09 | No-ball deliveries (`noball_runs > 0`) | {dq_metrics['noball_deliveries']:,} | Included in `batter_legal_ball_flag`, excluded from `bowler_legal_ball_flag` |",
        f"| DQ-10 | Orphan deliveries without matching `DIM_MATCH` | {dq_metrics['orphan_match_deliveries']:,} | Referential integrity check (must be `0` before Oracle FK load) |",
        "",
        "## 3. Delivery Ball-Status Breakdown",
    ]
    for status, cnt in sorted(ball_status_counts.items()):
        lines.append(f"- `{status}`: {cnt:,}")

    return "\n".join(lines) + "\n"


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate live DQ report from IPL CSVs.")
    parser.add_argument("--matches", type=Path, default=Path("data/raw/matches.csv"))
    parser.add_argument("--deliveries", type=Path, default=Path("data/raw/deliveries.csv"))
    parser.add_argument("--output", type=Path, default=Path("docs/data_quality_report_live.md"))
    args = parser.parse_args()

    matches_df = pd.read_csv(args.matches)
    deliveries_df = pd.read_csv(args.deliveries)
    tables, dq_metrics = clean_ipl_data(matches_df, deliveries_df)
    report_md = generate_dq_report_markdown(dq_metrics, tables)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(report_md, encoding="utf-8")
    print(f"Data quality report written to {args.output}")


if __name__ == "__main__":
    main()
