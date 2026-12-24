"""Run every analysis query in 04_SQL_Analysis and save each result as a CSV (Phase 5).

    python 05_Python/src/run_sql_queries.py

Output: 02_Data/Processed/sql_results/<QueryID>.csv  (R1.csv, R2.csv ... RECON.csv)
Why: so the numbers can be checked in Python and used in later notebooks without
copy-pasting from Workbench. Nothing is changed in the database (SELECT only).
Password: MYSQL_PWD environment variable, else a hidden prompt.
"""
import argparse
import getpass
import os
import re
import sys
from pathlib import Path

import pandas as pd
import pymysql

sys.path.append(str(Path(__file__).resolve().parent))
import config  # noqa: E402

SQL_DIR = config.ROOT / "04_SQL_Analysis"
OUT_DIR = config.PROCESSED_DIR / "sql_results"
HEADER = re.compile(r"^-- ([A-Z]\d)  ")


def split_blocks(path: Path):
    """Yield (query_id, sql_text). Files without ID headers are one block named by file."""
    blocks, current_id, current = [], None, []
    for line in path.read_text(encoding="utf-8").splitlines():
        m = HEADER.match(line)
        if m:
            if current_id:
                blocks.append((current_id, current))
            current_id, current = m.group(1), []
        elif current_id:
            current.append(line)
        else:
            current.append(line)
    if current_id:
        blocks.append((current_id, current))
    else:
        blocks.append((path.stem.replace("SQL_", "").upper()[:5], current))
    out = []
    for qid, lines in blocks:
        sql = "\n".join(l for l in lines if not l.strip().startswith("--")).strip()
        sql = "\n".join(l for l in sql.splitlines() if not l.strip().upper().startswith("USE "))
        sql = sql.strip().rstrip(";")
        if sql:
            out.append((qid, sql))
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="localhost")
    ap.add_argument("--port", type=int, default=3306)
    ap.add_argument("--user", default="root")
    args = ap.parse_args()
    password = os.environ.get("MYSQL_PWD") or getpass.getpass(f"MySQL password for {args.user}: ")

    conn = pymysql.connect(host=args.host, port=args.port, user=args.user, password=password,
                           database="marketplace_analytics", read_timeout=3600, autocommit=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    failed = 0
    for path in sorted(SQL_DIR.glob("*.sql")):
        for qid, sql in split_blocks(path):
            try:
                with conn.cursor() as cur:
                    cur.execute(sql)
                    cols = [d[0] for d in cur.description]
                    rows = cur.fetchall()
                df = pd.DataFrame(rows, columns=cols)
                df.to_csv(OUT_DIR / f"{qid}.csv", index=False)
                print(f"OK    {qid:<6} {len(df):>6} rows   ({path.name})")
            except Exception as exc:  # keep going, report at the end
                failed += 1
                print(f"FAIL  {qid:<6} {path.name}: {exc}")
    conn.close()
    print(f"\nSaved to {OUT_DIR}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
