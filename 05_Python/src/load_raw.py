"""Load the 9 Olist CSVs into the MySQL schema `marketplace_raw` (Phase 2).

Run from the project folder (virtual environment active):

    python 05_Python/src/load_raw.py

It uses the MYSQL_PWD environment variable if set, else asks for your MySQL
password (typing is hidden). Re-running is safe: each
raw table is emptied first, then reloaded from the CSV.

Why Python instead of LOAD DATA INFILE? It needs no server settings, handles
line breaks inside review comments, and keeps the exact text of every cell.
Blank cells become NULL (same rule as the Phase 1 profiling).
"""
import argparse
import getpass
import json
import os
import sys
from pathlib import Path

import pandas as pd
import pymysql

sys.path.append(str(Path(__file__).resolve().parent))
import config  # noqa: E402

TABLE_FOR = {
    "orders": "raw_orders",
    "order_items": "raw_order_items",
    "customers": "raw_customers",
    "sellers": "raw_sellers",
    "products": "raw_products",
    "payments": "raw_order_payments",
    "reviews": "raw_order_reviews",
    "geolocation": "raw_geolocation",
    "translation": "raw_category_translation",
}
CHUNK_ROWS = {"geolocation": 20000, "reviews": 5000}
DEFAULT_CHUNK = 20000


def load_one(conn, key: str) -> int:
    """Load one CSV; return number of data rows read from the file."""
    table = TABLE_FOR[key]
    fname = config.EXPECTED_FILES[key]
    cols = config.EXPECTED_COLUMNS[key]
    path = config.RAW_DIR / fname

    insert_cols = ["_src_row_id"] + cols + ["_source_file"]
    sql = (
        f"INSERT INTO marketplace_raw.{table} ({', '.join(insert_cols)}) "
        f"VALUES ({', '.join(['%s'] * len(insert_cols))})"
    )

    with conn.cursor() as cur:
        cur.execute(f"TRUNCATE TABLE marketplace_raw.{table}")
    conn.commit()

    total = 0
    reader = pd.read_csv(
        path, dtype=str, keep_default_na=False, na_values=[""],
        encoding="utf-8-sig", chunksize=CHUNK_ROWS.get(key, DEFAULT_CHUNK),
    )
    for chunk in reader:
        if list(chunk.columns) != cols:
            raise ValueError(f"{fname}: columns differ from the expected schema: {list(chunk.columns)}")
        chunk = chunk.astype(object).where(chunk.notna(), None)
        rows = [
            (total + i + 1, *vals, fname)
            for i, vals in enumerate(chunk.itertuples(index=False, name=None))
        ]
        with conn.cursor() as cur:
            cur.executemany(sql, rows)
        conn.commit()
        total += len(rows)
    return total


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="localhost")
    ap.add_argument("--port", type=int, default=3306)
    ap.add_argument("--user", default="root")
    args = ap.parse_args()

    # Password: use the MYSQL_PWD environment variable if set (visible typing in
    # PowerShell), otherwise ask with a hidden prompt.
    password = os.environ.get("MYSQL_PWD") or getpass.getpass(
        f"MySQL password for {args.user}@{args.host} (typing is hidden): "
    )
    conn = pymysql.connect(
        host=args.host, port=args.port, user=args.user, password=password,
        charset="utf8mb4", autocommit=False,
    )

    expected_p1 = {}
    p1 = config.PROCESSED_DIR / "phase1_summary.json"
    if p1.exists():
        expected_p1 = json.loads(p1.read_text()).get("row_counts", {})

    results, ok = [], True
    for key in TABLE_FOR:
        print(f"Loading {config.EXPECTED_FILES[key]} ...", flush=True)
        read_rows = load_one(conn, key)
        with conn.cursor() as cur:
            cur.execute(f"SELECT COUNT(*) FROM marketplace_raw.{TABLE_FOR[key]}")
            db_rows = cur.fetchone()[0]
        p1_rows = expected_p1.get(key)
        passed = (db_rows == read_rows) and (p1_rows is None or db_rows == p1_rows)
        ok &= passed
        results.append((TABLE_FOR[key], read_rows, db_rows, p1_rows, "PASS" if passed else "FAIL"))
    conn.close()

    print("\n{:<26}{:>12}{:>12}{:>14}  result".format("table", "csv_rows", "db_rows", "phase1_rows"))
    for t, r, d, p, s in results:
        print("{:<26}{:>12,}{:>12,}{:>14}  {}".format(t, r, d, f"{p:,}" if p is not None else "-", s))
    print("\nALL PASSED" if ok else "\nSOME CHECKS FAILED - do not continue; send me this output.")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
