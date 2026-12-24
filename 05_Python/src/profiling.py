"""Reusable, read-only profiling helpers for the raw Olist CSVs (Phase 1).

Design rule: the raw files are never modified. Everything is loaded as text
(dtype=str) so zip prefixes keep leading zeros and nothing is silently
re-typed; only blank cells are treated as missing.
"""
import hashlib
from pathlib import Path

import pandas as pd

import config


def sha256_of(path: Path, chunk: int = 1 << 20) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while block := f.read(chunk):
            h.update(block)
    return h.hexdigest()


def check_files(raw_dir: Path = None) -> pd.DataFrame:
    """Which of the 9 expected files are present?"""
    raw_dir = Path(raw_dir or config.RAW_DIR)
    rows = []
    for table, fname in config.EXPECTED_FILES.items():
        p = raw_dir / fname
        rows.append({
            "table": table,
            "file": fname,
            "found": p.exists(),
            "size_mb": round(p.stat().st_size / 1e6, 2) if p.exists() else None,
        })
    return pd.DataFrame(rows)


def load_raw(raw_dir: Path = None) -> dict:
    """Load all 9 CSVs as text. Raises if any file is missing."""
    raw_dir = Path(raw_dir or config.RAW_DIR)
    missing = [f for f in config.EXPECTED_FILES.values() if not (raw_dir / f).exists()]
    if missing:
        raise FileNotFoundError(f"Missing files in {raw_dir}: {missing}")
    return {
        table: pd.read_csv(
            raw_dir / fname,
            dtype=str,
            keep_default_na=False,
            na_values=[""],
            encoding="utf-8-sig",
        )
        for table, fname in config.EXPECTED_FILES.items()
    }


def file_inventory(dfs: dict, raw_dir: Path = None) -> pd.DataFrame:
    raw_dir = Path(raw_dir or config.RAW_DIR)
    rows = []
    for table, fname in config.EXPECTED_FILES.items():
        p = raw_dir / fname
        rows.append({
            "table": table,
            "file": fname,
            "rows": len(dfs[table]),
            "columns": dfs[table].shape[1],
            "size_mb": round(p.stat().st_size / 1e6, 2),
            "sha256": sha256_of(p),
        })
    return pd.DataFrame(rows)


def schema_check(dfs: dict) -> pd.DataFrame:
    rows = []
    for table, expected in config.EXPECTED_COLUMNS.items():
        actual = list(dfs[table].columns)
        missing = [c for c in expected if c not in actual]
        extra = [c for c in actual if c not in expected]
        rows.append({
            "table": table,
            "missing_columns": missing,
            "unexpected_columns": extra,
            "status": "OK" if not missing and not extra else "CHECK",
        })
    return pd.DataFrame(rows)


def column_profile(table: str, df: pd.DataFrame) -> pd.DataFrame:
    n = len(df)
    rows = []
    for col in df.columns:
        s = df[col]
        lens = s.dropna().astype(str).str.len()
        rows.append({
            "table": table,
            "column": col,
            "rows": n,
            "null_count": int(s.isna().sum()),
            "null_pct": round(100 * s.isna().mean(), 2) if n else 0.0,
            "distinct": int(s.nunique(dropna=True)),
            "min_len": int(lens.min()) if len(lens) else None,
            "max_len": int(lens.max()) if len(lens) else None,
        })
    return pd.DataFrame(rows)


def key_report(table: str, df: pd.DataFrame, key: list) -> dict:
    n = len(df)
    null_key_rows = int(df[key].isna().any(axis=1).sum())
    distinct = int(len(df[key].dropna().drop_duplicates()))
    return {
        "table": table,
        "key": "+".join(key),
        "rows": n,
        "null_key_rows": null_key_rows,
        "distinct_keys": distinct,
        "duplicate_key_rows": n - null_key_rows - distinct,
        "full_row_duplicates": int(df.duplicated().sum()),
        "key_is_unique": (n - null_key_rows - distinct) == 0 and null_key_rows == 0,
    }


def orphan_report(dfs: dict, relationships: list) -> pd.DataFrame:
    rows = []
    for child, ccol, parent, pcol in relationships:
        c = dfs[child][ccol].dropna()
        parent_vals = set(dfs[parent][pcol].dropna())
        is_orphan = ~c.isin(parent_vals)
        rows.append({
            "relationship": f"{child}.{ccol} -> {parent}.{pcol}",
            "child_rows_checked": len(c),
            "orphan_rows": int(is_orphan.sum()),
            "orphan_distinct_values": int(c[is_orphan].nunique()),
        })
    return pd.DataFrame(rows)
