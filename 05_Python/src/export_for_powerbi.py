"""Export analytics tables to CSV for Power BI, and small summary 'cubes' for the web dashboard (Phase 9).

    python 05_Python/src/export_for_powerbi.py

Writes:
  06_PowerBI/data/*.csv                       (import these into Power BI; see PowerQuery_Import_Guide.md)
  02_Data/Processed/dashboard_data/*.csv      (month x state x category summaries for the web dashboard)
  ~/Downloads/dashboard_data.zip              (same cubes zipped; you attach this to the chat)
Read-only: only SELECT statements. Password: MYSQL_PWD environment variable, else a hidden prompt.
"""
import shutil
import sys
import zipfile
from pathlib import Path

import pandas as pd

sys.path.append(str(Path(__file__).resolve().parent))
import config  # noqa: E402
from db_utils import get_conn, read_sql  # noqa: E402

PBI = config.ROOT / "06_PowerBI" / "data"
CUBE = config.PROCESSED_DIR / "dashboard_data"
PBI.mkdir(parents=True, exist_ok=True)
CUBE.mkdir(parents=True, exist_ok=True)

TABLES = {
    "dim_date": "SELECT date_key, full_date, year_num, quarter_num, month_num, month_name, month_label, day_of_week, day_name, is_weekend FROM dim_date",
    "dim_geography": "SELECT zip_code_prefix, city, state, macro_region, has_coordinates FROM dim_geography",
    "dim_customer": "SELECT customer_key, zip_code_prefix, city, state FROM dim_customer",
    "dim_seller": "SELECT seller_key, seller_id, zip_code_prefix, city, state FROM dim_seller",
    "dim_product": "SELECT product_key, product_id, category_en, weight_g, volume_cm3 FROM dim_product",
    "fact_orders": """SELECT order_id, customer_key, customer_zip, customer_state, order_status, purchased_at, delivered_customer_at,
                      estimated_delivery_date, delivery_days, delay_days, is_delivered, is_cancelled, is_unavailable, is_late,
                      has_items, item_count, seller_count, item_value, freight_value, payment_value_total, review_score_latest
                      FROM fact_orders""",
    "fact_order_items": "SELECT order_id, order_item_id, product_key, seller_key, price, freight_value FROM fact_order_items",
    "fact_payments": "SELECT order_id, payment_sequential, payment_type, payment_installments, payment_value FROM fact_payments",
}

ORDERS_CUBE = """
SELECT d.month_label AS month, COALESCE(f.customer_state, 'NA') AS state,
       COUNT(*) AS orders, SUM(f.has_items) AS orders_with_items,
       ROUND(SUM(f.item_value), 2) AS gmv, ROUND(SUM(f.freight_value), 2) AS freight,
       SUM(f.is_cancelled) AS cancelled, SUM(f.is_unavailable) AS unavailable,
       COUNT(f.is_late) AS delivered_measured, SUM(f.is_late) AS late_orders,
       ROUND(SUM(CASE WHEN f.is_late = 1 THEN f.item_value END), 2) AS late_item_value,
       ROUND(SUM(CASE WHEN f.is_cancelled = 1 THEN f.item_value END), 2) AS cancelled_item_value,
       SUM(CASE WHEN f.is_late = 1 AND f.delay_days >= 8 THEN 1 ELSE 0 END) AS late_8plus_orders,
       COUNT(f.review_score_latest) AS reviewed, SUM(f.review_score_latest) AS review_score_sum,
       SUM(CASE WHEN f.review_score_latest <= 2 THEN 1 ELSE 0 END) AS low_review_orders,
       SUM(f.delivery_days) AS delivery_days_sum, COUNT(f.delivery_days) AS delivery_days_n
FROM fact_orders f JOIN dim_date d ON d.date_key = f.purchase_date_key
GROUP BY d.month_label, COALESCE(f.customer_state, 'NA')
ORDER BY d.month_label, state"""

ITEMS_CUBE = """
SELECT d.month_label AS month, COALESCE(o.customer_state, 'NA') AS state, p.category_en AS category,
       COUNT(*) AS item_rows, ROUND(SUM(i.price), 2) AS gmv, ROUND(SUM(i.freight_value), 2) AS freight
FROM fact_order_items i
JOIN fact_orders o ON o.order_id = i.order_id
JOIN dim_date d ON d.date_key = o.purchase_date_key
JOIN dim_product p ON p.product_key = i.product_key
GROUP BY d.month_label, COALESCE(o.customer_state, 'NA'), p.category_en
ORDER BY d.month_label, state, category"""


def tidy(df: pd.DataFrame) -> pd.DataFrame:
    """Whole-number columns that contain blanks are read as 5.0, 6.0 ...; write them as 5, 6 instead."""
    for c in df.columns:
        if df[c].dtype == "float64":
            non_null = df[c].dropna()
            if len(non_null) and (non_null == non_null.round()).all():
                df[c] = df[c].astype("Int64")
    return df


def main() -> int:
    conn = get_conn()
    for name, sql in TABLES.items():
        df = tidy(read_sql(conn, sql))
        df.to_csv(PBI / f"{name}.csv", index=False)
        print(f"OK  {name:<18} {len(df):>8,} rows  -> 06_PowerBI/data/{name}.csv")
    seg = config.PROCESSED_DIR / "seller_segments.csv"
    if seg.exists():
        shutil.copy(seg, PBI / "seller_segments.csv")
        print("OK  seller_segments    copied from 02_Data/Processed")
    else:
        print("NOTE seller_segments.csv not found (run notebook 05 first); Power BI page 4 segment visuals need it")

    oc = tidy(read_sql(conn, ORDERS_CUBE))
    ic = tidy(read_sql(conn, ITEMS_CUBE))
    conn.close()
    oc.to_csv(CUBE / "cube_orders.csv", index=False)
    ic.to_csv(CUBE / "cube_items.csv", index=False)
    # tie-out so the dashboard cannot drift from the verified numbers
    print(f"\nCube check: orders {int(oc.orders.sum()):,} | GMV {oc.gmv.sum():,.2f} (items cube GMV {ic.gmv.sum():,.2f}) | late {int(oc.late_orders.sum()):,} of {int(oc.delivered_measured.sum()):,}")
    extra = [config.PROCESSED_DIR / "sql_results" / f"{n}.csv" for n in ("C1", "C2", "C3", "S1", "S4", "R3", "D3", "D4", "E1")]
    extra += [config.PROCESSED_DIR / "seller_segments.csv", config.PROCESSED_DIR / "scenarios.csv", config.PROCESSED_DIR / "insights_register.csv"]
    zpath = Path.home() / "Downloads" / "dashboard_data.zip"
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as z:
        for f in (CUBE / "cube_orders.csv", CUBE / "cube_items.csv", *extra):
            if f.exists():
                z.write(f, f.name)
    print(f"\nZipped for the chat: {zpath}  ({zpath.stat().st_size/1024:,.0f} KB)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
