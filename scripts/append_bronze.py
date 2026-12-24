"""
Add locally ingested bronze rows to another database. Only ever inserts.

Bronze is the one layer we cannot rebuild: it holds frozen predictions, fan
discussions and data the providers may stop serving. So a history load is
ingested into its own local file and then added here, instead of replacing the
schema the way push_to_prod.py does.

  * Rows the target already has are skipped, so a second run adds nothing.
  * _ingested_at travels unchanged. Silver only reads rows newer than the ones
    it already holds, so history that is older than the last nightly is NOT
    transformed on MotherDuck. Build silver locally and upload it instead.
  * All tables go in one transaction: everything arrives, or nothing does.

Usage:
  python scripts/append_bronze.py --source local/new_leagues.duckdb --target local/superligaen.duckdb
  python scripts/append_bronze.py --source local/new_leagues.duckdb --target md:superligaen_dev --confirm

--target has no default on purpose. Without --confirm nothing is written.
"""

import argparse
import logging
import os

import duckdb
from dotenv import load_dotenv

load_dotenv()

logging.basicConfig(level=logging.INFO, format="%(asctime)s [%(levelname)s] %(message)s")
log = logging.getLogger(__name__)

COLUMNS = "id, raw_json, _season_id, _fixture_date, _league_id, _ingested_at"

# A bronze row is one entity within one season and league: a club appears once
# per season, a fixture once. IS NOT DISTINCT FROM because tables without a
# season or league leave those columns NULL.
SAME_ROW = """
    t.id = s.id
    AND t._season_id IS NOT DISTINCT FROM s._season_id
    AND t._league_id IS NOT DISTINCT FROM s._league_id
"""


def connect(target: str) -> duckdb.DuckDBPyConnection:
    if target.startswith("md:"):
        return duckdb.connect(f"{target}?motherduck_token={os.environ['MOTHERDUCK_TOKEN']}")
    if not os.path.exists(target):
        raise SystemExit(f"Target file does not exist: {target}")
    return duckdb.connect(target)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", required=True, help="Local DuckDB file holding the new bronze rows")
    parser.add_argument("--target", required=True, help="Local DuckDB file, or md:<database>")
    parser.add_argument("--confirm", action="store_true", help="Required to write. Without it, only counts are shown")
    args = parser.parse_args()

    if not os.path.exists(args.source):
        raise SystemExit(f"Source file does not exist: {args.source}")

    conn = connect(args.target)
    database = conn.execute("SELECT current_database()").fetchone()[0]
    conn.execute(f"ATTACH '{os.path.abspath(args.source)}' AS src (READ_ONLY)")

    tables = [r[0] for r in conn.execute("""
        SELECT table_name FROM duckdb_tables()
        WHERE database_name = 'src' AND schema_name = 'bronze'
        ORDER BY table_name
    """).fetchall()]

    log.info("%s: %s → %s", "WRITING" if args.confirm else "DRY RUN", args.source, args.target)
    conn.execute("BEGIN TRANSACTION")
    try:
        total = 0
        for table in tables:
            target = f'"{database}".bronze.{table}'
            source_rows = conn.execute(f"SELECT COUNT(*) FROM src.bronze.{table}").fetchone()[0]
            if not source_rows:
                continue
            new = f"FROM src.bronze.{table} s WHERE NOT EXISTS (SELECT 1 FROM {target} t WHERE {SAME_ROW})"
            missing = conn.execute(f"SELECT COUNT(*) {new}").fetchone()[0]
            if args.confirm and missing:
                before = conn.execute(f"SELECT COUNT(*) FROM {target}").fetchone()[0]
                conn.execute(f"INSERT INTO {target} ({COLUMNS}) SELECT {COLUMNS} {new}")
                after = conn.execute(f"SELECT COUNT(*) FROM {target}").fetchone()[0]
                if after - before != missing:
                    raise RuntimeError(f"{table}: expected {missing} new rows, got {after - before}")
            log.info("  %-32s %6d in source, %6d new", table, source_rows, missing)
            total += missing
        conn.execute("COMMIT" if args.confirm else "ROLLBACK")
    except Exception:
        conn.execute("ROLLBACK")
        raise
    finally:
        conn.close()

    log.info("Done — %d rows %s", total, "added" if args.confirm else "would be added")


if __name__ == "__main__":
    main()
