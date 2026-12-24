"""Independent check: recompute key numbers in pandas straight from the raw CSVs and
compare with the SQL results saved by run_sql_queries.py (Phase 5).

    python 05_Python/src/crosscheck_sql_vs_pandas.py

SQL and Python use different code paths, so agreement means the logic is right.
Money tolerance 0.01; counts must match exactly. Saves 02_Data/Processed/crosscheck_sql_vs_pandas.csv
"""
import sys
from pathlib import Path

import pandas as pd

sys.path.append(str(Path(__file__).resolve().parent))
import config  # noqa: E402

RES = config.PROCESSED_DIR / "sql_results"


def rd(key):
    return pd.read_csv(config.RAW_DIR / config.EXPECTED_FILES[key], dtype=str, keep_default_na=True)


def sql(name):
    return pd.read_csv(RES / f"{name}.csv")


rows = []


def check(name, py, sq, tol=0.0):
    ok = abs(float(py) - float(sq)) <= tol
    rows.append({"check": name, "python_pandas": py, "sql": sq, "result": "PASS" if ok else "FAIL"})


orders = rd("orders")
items = rd("order_items")
cust = rd("customers")
pay = rd("payments")
prod = rd("products")
trans = rd("translation")
items["price"] = items["price"].astype(float)
items["freight_value"] = items["freight_value"].astype(float)
for c in ["order_purchase_timestamp", "order_delivered_customer_date", "order_estimated_delivery_date"]:
    orders[c] = pd.to_datetime(orders[c])

# --- headline (R1, O1)
gmv_all = items["price"].sum()
r1 = sql("R1").set_index("view_name")
check("R1 headline GMV (all orders with items)", round(gmv_all, 2), r1.loc["All orders with items", "gmv"], 0.01)
check("R1 orders with items", items["order_id"].nunique(), r1.loc["All orders with items", "orders_with_items"])
deliv_ids = set(orders.loc[orders["order_status"] == "delivered", "order_id"])
gmv_del = items.loc[items["order_id"].isin(deliv_ids), "price"].sum()
check("R1 delivered GMV", round(gmv_del, 2), r1.loc["Delivered orders only", "gmv"], 0.01)
check("R1 freight charged (all)", round(items["freight_value"].sum(), 2), r1.loc["All orders with items", "freight_charged"], 0.01)
check("R1 AOV excl. freight", round(gmv_all / items["order_id"].nunique(), 2), r1.loc["All orders with items", "aov_excl_freight"], 0.01)

o1 = sql("O1").set_index("order_status")
check("O1 total orders", len(orders), o1["orders"].sum())
check("O1 cancelled orders", (orders["order_status"] == "canceled").sum(), o1.loc["canceled", "orders"] if "canceled" in o1.index else 0)

# --- delivery (D1): delivery DATE > estimated date, delivered orders with a date
d = orders[(orders["order_status"] == "delivered") & orders["order_delivered_customer_date"].notna()
           & orders["order_estimated_delivery_date"].notna()]
late = (d["order_delivered_customer_date"].dt.normalize() > d["order_estimated_delivery_date"].dt.normalize())
d1 = sql("D1").iloc[0]
check("D1 orders measured", len(d), d1["orders_measured"])
check("D1 late orders", int(late.sum()), d1["late_orders"])
check("D1 late %", round(100 * late.mean(), 2), d1["late_pct"], 0.01)

# --- customers (C1): people with 1 / 2+ non-cancelled, non-unavailable orders
o = orders[~orders["order_status"].isin(["canceled", "unavailable"])].merge(
    cust[["customer_id", "customer_unique_id"]], on="customer_id", how="left")
per = o.groupby("customer_unique_id").size()
c1 = sql("C1")
check("C1 customers with a purchase", len(per), c1["customers"].sum())
one = c1.loc[c1["purchase_group"] == "1 purchase", "customers"].sum()
check("C1 one-time customers", int((per == 1).sum()), one)
check("C1 repeat customers", int((per >= 2).sum()), c1["customers"].sum() - one)

# --- payments (R3)
pay["payment_value"] = pay["payment_value"].astype(float)
r3 = sql("R3").set_index("payment_type")
for t, v in pay.groupby("payment_type")["payment_value"].sum().items():
    check(f"R3 payment value: {t}", round(v, 2), r3.loc[t, "payment_value"] if t in r3.index else 0, 0.01)

# --- region (G1): the order's own customer state
oc = orders.merge(cust[["customer_id", "customer_state"]], on="customer_id", how="left")
st = items.merge(oc[["order_id", "customer_state"]], on="order_id", how="left").groupby("customer_state")["price"].sum().sort_values(ascending=False)
g1 = sql("G1")
check("G1 top state GMV", round(st.iloc[0], 2), g1.loc[g1["gmv_rank"] == 1, "gmv"].iloc[0], 0.01)
check("G1 top state name matches (1 = yes)", 1, int(g1.loc[g1["gmv_rank"] == 1, "state"].iloc[0] == st.index[0]))

# --- category (K1): rank-1 category GMV
p = prod[["product_id", "product_category_name"]].merge(trans, on="product_category_name", how="left")
p["cat"] = p["product_category_en"] if "product_category_en" in p else p.iloc[:, -1]
p["cat"] = p["cat"].fillna(p["product_category_name"]).fillna("unknown")
cat = items.merge(p[["product_id", "cat"]], on="product_id", how="left").groupby("cat")["price"].sum().sort_values(ascending=False)
k1 = sql("K1")
check("K1 top category GMV", round(cat.iloc[0], 2), k1.loc[k1["gmv_rank"] == 1, "gmv"].iloc[0], 0.01)

# --- seller (S1): rank-1 seller GMV
sg = items.groupby("seller_id")["price"].sum().sort_values(ascending=False)
s1 = sql("S1")
check("S1 top seller GMV", round(sg.iloc[0], 2), s1.loc[s1["gmv_rank"] == 1, "gmv"].iloc[0], 0.01)

out = pd.DataFrame(rows)
print(out.to_string(index=False))
out.to_csv(config.PROCESSED_DIR / "crosscheck_sql_vs_pandas.csv", index=False)
print(f"\n{(out['result'] == 'PASS').sum()} PASS, {(out['result'] == 'FAIL').sum()} FAIL")
sys.exit(0 if (out["result"] == "PASS").all() else 1)
