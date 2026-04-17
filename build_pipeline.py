"""One-command build pipeline: raw CSVs → DuckDB → Parquet for Power BI.

Usage:
    pip install duckdb
    python build_pipeline.py
"""
import duckdb
from pathlib import Path
import sys

ROOT = Path(__file__).parent
DB_PATH = ROOT / "f1.duckdb"
SQL_FILES = ["create_duckdb.sql", "load_duckdb.sql", "views_duckdb.sql", "export_parquet.sql"]


def run_sql_file(con, path: Path) -> None:
    print(f"  › {path.name}")
    con.execute(path.read_text(encoding="utf-8"))


def sanity_check(con) -> None:
    checks = [
        ("circuits", 70),
        ("drivers", 800),
        ("races", 1000),
        ("results", 25000),
        ("lap_times", 500000),
        ("fact_results", 25000),
        ("v_driver_career_summary", 800),
    ]
    print("\n  Sanity check:")
    for table, expected_min in checks:
        count = con.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
        status = "OK" if count >= expected_min else "LOW"
        print(f"    [{status}] {table:<30} {count:>10,} rows  (expected >= {expected_min:,})")


def main() -> int:
    print(f"Building pipeline → {DB_PATH}\n")

    if DB_PATH.exists():
        DB_PATH.unlink()

    (ROOT / "parquet_exports").mkdir(exist_ok=True)

    con = duckdb.connect(str(DB_PATH))
    try:
        for name in SQL_FILES:
            run_sql_file(con, ROOT / name)
        sanity_check(con)
    finally:
        con.close()

    parquet_dir = ROOT / "parquet_exports"
    if parquet_dir.exists():
        files = sorted(parquet_dir.glob("*.parquet"))
        total_mb = sum(f.stat().st_size for f in files) / (1024 * 1024)
        print(f"\n  Parquet exports: {len(files)} files, {total_mb:.1f} MB total")
        print(f"  Location: {parquet_dir}")

    print("\nDone. Next: open Power BI Desktop → Get data → Parquet.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
