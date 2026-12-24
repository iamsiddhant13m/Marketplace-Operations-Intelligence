# SQL Documentation (Phase 5)

All queries read only the **analytics** layer (`marketplace_analytics`). Each query has a 6-note header in its file: **Question / Logic / Grain / Label / Check / Limits**.

Labels: **Observed** = straight from data · **Derived** = calculated from observed · **Exposure** = order value tied to a problem (not lost revenue) · **Scenario/Estimated** = used only from Phase 8 on.

| ID | File | Question | Technique |
|---|---|---|---|
| R1 | Revenue | Headline GMV, AOV | Aggregation |
| R2 | Revenue | Monthly GMV and MoM growth | CTE, LAG |
| R3 | Revenue | Payment-method mix | GROUP BY, window share |
| R4 | Revenue | Freight vs item value by category | JOIN, HAVING |
| O1 | Order | Status distribution, cancelled/unavailable exposure | Conditional aggregation |
| O2 | Order | Monthly orders and cancellation rate | CASE, date functions |
| O3 | Order | Lifecycle stage durations | Date differences, anomaly handling |
| D1 | Delivery | On-time vs late KPIs | Aggregation |
| D2 | Delivery | Estimated vs actual by month, rolling 3-month late % | CTE, rolling window |
| D3 | Delivery | Delay buckets | CASE |
| D4 | Delivery | Delay vs review score (H1) | Order-level join |
| S1 | Seller | Top 20 sellers by GMV | RANK |
| S2 | Seller | Reliability scorecard (30+ orders) | CTE, conditional aggregation |
| S3 | Seller | High-volume, low-reliability sellers | NTILE, DENSE_RANK |
| S4 | Seller | GMV concentration (top 1/5/10/20% of sellers) | Window functions |
| C1 | Customer | One-time vs repeat (H5) | `customer_unique_id` |
| C2 | Customer | RFM segments | NTILE |
| C3 | Customer | Monthly cohort retention | Cohort, month offset |
| G1 | Regional | State GMV ranking | RANK, cumulative share |
| G2 | Regional | State late rate and rank | HAVING, RANK, benchmark gap |
| G3 | Regional | Demand vs supply by state | Two aggregates, then join |
| K1 | Category | Top categories and share | RANK |
| K2 | Category | Top 3 sellers per category | ROW_NUMBER |
| K3 | Category | Category month-over-month change | LAG |
| E1 | Exposure | Order value tied to cancelled / unavailable / late orders | Conditional aggregation |
| E2 | Exposure | Exposure by state | Aggregation |
| E3 | Exposure | Exposure by category (top 20) | Item-level join |
| E4 | Exposure | Exposure by month | Aggregation |

`SQL_Reconciliation.sql` ties these queries to each other (17 checks, all must be PASS).

## Rules used everywhere
- Money: GMV = SUM(price), freight excluded (D-001). Order value is not profit; freight charged is not logistics cost.
- No join fan-out: items, payments and reviews are never joined row-to-row. Order-level questions use `fact_orders`; item-level questions use `fact_order_items`; seller x order questions collapse items to one row per (seller, order) first.
- Late = delivery date > estimated date, delivered orders with a date only (D-003, D-023).
- Repeat / RFM / cohort use `customer_unique_id` and count only orders that are not cancelled or unavailable (D-025).
- Trend conclusions use 2017-01 to 2018-08 only (D-011).

## How results are saved
`python 05_Python/src/run_sql_queries.py` runs every query and saves `02_Data/Processed/sql_results/<ID>.csv`.
`python 05_Python/src/crosscheck_sql_vs_pandas.py` recomputes key numbers from the raw CSVs in pandas and compares (PASS/FAIL).
