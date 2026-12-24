# Blueprint: Marketplace Operations & Profitability Intelligence
**Status:** Draft v1 for approval (Phase 0, planning only; no analysis has been run)
**Date:** 2 Dec 2026

---

## 0. Environment check (done before planning)

| Item | Finding | Consequence |
|---|---|---|
| Olist CSVs | **Not present** in the workspace | You download them (steps below). I can't fetch them: Kaggle needs a login and this sandbox only reaches package registries/GitHub. |
| MySQL 8.0 | Not installed here | All SQL is written for MySQL 8.0 and **run on your machine**. I will not quote results I haven't seen. |
| Power BI Desktop | Not available (Windows desktop app) | I deliver the import-ready model, Power Query steps, DAX and visual specs. **You build the .pbix.** No .pbix is claimed until it exists. |
| Python here | 3.13 with pandas, numpy, scipy, matplotlib, openpyxl | If you upload the CSVs to the chat, I can run Python cross-checks and give you real numbers. |

**How to get the data (verified source only):**
1. Log in at https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce and click **Download** (zip), or use the Kaggle CLI: `kaggle datasets download -d olistbr/brazilian-ecommerce` (needs an API token from Kaggle account settings).
2. Unzip into `02_Data/Raw/`. You should see exactly 9 CSVs (names in `02_Data/Dataset_Inventory.md`).
3. Do not open/save them in Excel (it can alter zip prefixes with leading zeros and date formats). Keep them read-only.
4. Phase 1 records row counts and SHA-256 hashes so the load is provable.
5. Check the dataset's licence on the Kaggle page before publishing any data on GitHub. Default plan: **don't commit the CSVs** (`.gitignore` already excludes them).

---

## 1. Project architecture (A)

```
Kaggle CSVs (9)
   │  read-only
   ▼
02_Data/Raw ──LOAD──► marketplace_raw        (as-is, all text + load metadata)
                          │  clean / type / dedupe / validate
                          ▼
                     marketplace_staging     (typed, standardised, DQ log, traceable)
                          │  model (star schema, order-level pre-aggregation)
                          ▼
                     marketplace_analytics   (dims + facts + views)
                    ┌─────┼───────────────┐
                    ▼     ▼               ▼
             SQL analysis  Python        Power BI
             (24 queries)  (notebooks)   (5-page dashboard)
                    └─────┼───────────────┘
                          ▼
           Cross-validation (same KPI must match in all 3)
                          ▼
        Insights ► Module G exposure ► Recommendations ► Portfolio
```

**Principles**
- Raw is immutable. All fixes happen downstream and are logged.
- Know the grain of every table before joining. Aggregate to order level first, then join.
- One definition per KPI (KPI dictionary), reused in SQL, Python and DAX.
- Every number in the report traces to a query/notebook cell that ran on the real data.
- Four labels on every figure: **Observed / Derived / Estimated exposure / Scenario**. Profit is never reported (no cost/commission data).

---

## 2. Decisions I need you to confirm

| # | Decision | My default | Why |
|---|---|---|---|
| 1 | **GMV** | `SUM(price)` from order items = item value, **excluding freight**. "Order value incl. freight" = price + freight, shown separately. Payments reconciled as a validation check, not as GMV. | Standard marketplace definition; payments can include instalment/voucher quirks. |
| 2 | **Which statuses count in headline GMV** | Headline = all orders that have items ("Gross GMV"); also show Delivered GMV; cancelled/unavailable value reported in Module G. | Keeps cancellation exposure visible instead of hiding it. |
| 3 | **Late delivery** | Delivered orders only; late if `DATE(delivered_customer_date) > DATE(estimated_delivery_date)`. | Estimated date is a date, so same-day deliveries shouldn't count as late (I'll verify the time part in Phase 1). |
| 4 | **Customer identity** | `customer_unique_id` (dim_customer grain). `customer_id` is per-order and kept only as a degenerate key. | Your rule #6. |
| 5 | **Reviews → order** | `fact_reviews` keeps every review; order-level analysis uses the **latest** review per order. | Some orders have multiple reviews; avoids fan-out. |
| 6 | **Geography** | State (27 UFs) is the main lens; zip-prefix centroid (avg lat/lng) only for the map; a 5-macro-region mapping is added as a *derived* attribute. | Geolocation has many rows per prefix. |
| 7 | **Seller thresholds** (min orders, "high volume") | Decided **after profiling** the distribution, not now. | Avoids arbitrary cut-offs. |
| 8 | **Raw layer types** | Text columns + `_source_file`, `_loaded_at`. | Preserves source exactly; typing happens in staging. |
| 9 | **Time window** | Use the full range; flag sparse/partial months at the ends after profiling. | Don't assume; check. |
| 10 | **Folder changes** | See section 4 (adds `src/`, decision log, KPI dictionary, a load script). | Reproducibility and rule #12. |

---

## 3. Database architecture (F)

Three schemas, one-directional flow raw → staging → analytics. Full detail, grains, join rules and Mermaid ER diagram: `03_Database/07_ER_Diagram/ER_Diagram.md`.

| Schema | Tables | Notes |
|---|---|---|
| `marketplace_raw` | 9 `raw_*` tables | All text columns + load metadata |
| `marketplace_staging` | 9 `stg_*` tables + `dq_issue_log` + `etl_run_log` | Typed, deduped, flagged; each row keeps `_src_row_id` |
| `marketplace_analytics` | `dim_customer`, `dim_seller`, `dim_product`, `dim_date`, `dim_geography`, `fact_orders`, `fact_order_items`, `fact_payments`, `fact_reviews`, plus reporting views | Star schema; `fact_orders` is order-grain with pre-aggregated items/payments/review |

---

## 4. Project folder structure (G)

Your structure, kept intact. **Additions (documented changes) marked ➕.**

```
Marketplace-Operations-Intelligence/
├── 00_Blueprint.md                     ➕ this file
├── Decision_Log.md                     ➕ every analytical decision (rule #12)
├── requirements.txt                    ➕
├── .gitignore                          ➕ (excludes raw CSVs, .env, checkpoints)
├── 01_Business_Understanding/
│   ├── Project_Charter.md
│   ├── Business_Problem_Statement.md
│   ├── Business_Questions.md
│   └── Hypothesis_Register.md
├── 02_Data/
│   ├── Raw/                            (you place the 9 CSVs here)
│   ├── Processed/
│   ├── Dataset_Inventory.md            ➕ (inventory + data dictionary template)
│   └── Data_Dictionary.xlsx            (built in Phase 2 from the template)
├── 03_Database/
│   ├── 01_Create_Schemas.sql
│   ├── 02_Create_Raw_Tables.sql
│   ├── 02b_Load_Raw_Data.sql           ➕ (LOAD DATA script)
│   ├── 03_Create_Staging_Tables.sql
│   ├── 04_Create_Analytics_Tables.sql
│   ├── 05_Create_Indexes.sql
│   ├── 06_Data_Validation.sql
│   └── 07_ER_Diagram/ER_Diagram.md
├── 04_SQL_Analysis/
│   ├── Revenue_Analysis.sql … Category_Analysis.sql   (7 files)
│   └── SQL_Documentation.md            ➕
├── 05_Python/
│   ├── src/ (config.py, db.py, metrics.py)  ➕ reusable code
│   ├── 01_Data_Exploration.ipynb … 07_Business_Insights.ipynb  (7 notebooks)
│   └── Notebook_Documentation.md       ➕
├── 06_PowerBI/
│   ├── Marketplace_Dashboard.pbix      (built by you; not claimed until it exists)
│   ├── Dashboard_Design.md
│   ├── DAX_Measures.md
│   ├── KPI_Dictionary.md               ➕
│   └── PowerQuery_Import_Guide.md      ➕
├── 07_Business_Recommendations/
│   ├── Management_Report.md
│   ├── Scenario_Analysis.xlsx
│   └── Operational_Action_Plan.xlsx
└── 08_Portfolio/
    ├── README.md
    ├── Project_Presentation.md
    └── Resume_Bullets.md
```

---

## 5. Technology & dependencies (H)

| Tool | Requirement | Notes |
|---|---|---|
| MySQL | 8.0 Community + MySQL Workbench | Needs window functions/CTEs (8.0+). Enable `local_infile` for `LOAD DATA LOCAL INFILE` (geolocation is ~1M rows; Workbench's import wizard is too slow). |
| Python | 3.10+ | Virtual env recommended |
| Python libs | pandas, numpy, scipy, matplotlib, jupyterlab, sqlalchemy, pymysql, openpyxl, python-dotenv, statsmodels (multiple-testing correction only) | See `requirements.txt` |
| Power BI Desktop | Latest, **Windows** | On Mac you'd need a Windows VM; tell me which OS you're on |
| Excel | Any recent | Validation + Data_Dictionary/Scenario/Action-plan sheets |
| Git/GitHub | Git 2.x | Portfolio repo |
| Optional | Kaggle CLI | Faster download |

---

## 6. Implementation roadmap (I)

Each phase ends with validation checks and **waits for your confirmation**.

| Phase | What | Output | Key validation |
|---|---|---|---|
| **0** | Blueprint approval + your setup (install tools, download data, create repo) | This pack | 9 files present, hashes recorded |
| **1** | Data profiling in Python (shape, types, nulls, dupes, key uniqueness, date ranges, status values) | `01_Data_Exploration.ipynb`, `Dataset_Inventory.md` filled with *actual* counts | Row counts match raw tables later |
| **2** | MySQL schemas + raw load | `01`, `02`, `02b` SQL | Raw row counts = CSV row counts |
| **3** | Staging: typing, dedupe rules, DQ log; Python cleaning mirror | `03` SQL, `06_Data_Validation.sql` (part 1), `02_Data_Cleaning.ipynb` | PK uniqueness, FK orphans = 0 or logged |
| **4** | Analytics star schema + indexes | `04`, `05` SQL | Order count, GMV, payment total reconcile to staging; no fan-out |
| **5** | SQL analysis (24 queries, 7 files) | 7 `.sql` + `SQL_Documentation.md` | Headline KPIs match Python |
| **6** | EDA + hypothesis tests (H1–H5) | Notebooks 03, 04 | Assumption checks, effect sizes |
| **7** | Seller segmentation + customer/RFM | Notebooks 05, 06 | Segment sizes sum to totals |
| **8** | Business insights + Module G exposure | Notebook 07 | Exposure labelled Observed/Derived/Estimated |
| **9** | Power BI: Power Query, model, DAX, dashboard spec; you build the .pbix | `06_PowerBI/*` | Each major measure = SQL result |
| **10** | Recommendations, scenarios, action plan | `07_*` | Every recommendation has 7 required fields; scenarios labelled hypothetical |
| **11** | Portfolio docs, README, presentation, resume bullets | `08_*` | Every claim traceable to a result |

---

## 7. SQL query catalogue (24 planned; each documented with the 6 required parts)

| File | Queries (technique) |
|---|---|
| **Revenue** | R1 headline GMV/AOV (agg) · R2 monthly GMV + MoM growth (CTE, LAG) · R3 payment-method mix (GROUP BY, share via window) · R4 freight-to-item ratio by category (JOIN, HAVING) |
| **Order** | O1 status distribution (conditional agg) · O2 monthly orders & cancellation rate (CASE, date funcs) · O3 lifecycle stage durations (date diff) |
| **Delivery** | D1 on-time vs late KPIs · D2 estimated vs actual by month (rolling window) · D3 delay-bucket distribution (CASE) · D4 delay vs review score (order-level join) |
| **Seller** | S1 top sellers by GMV (RANK) · S2 reliability scorecard (CTE, conditional agg) · S3 high-volume/low-reliability (subquery, NTILE/DENSE_RANK) · S4 GMV concentration (running share) |
| **Customer** | C1 one-time vs repeat (`customer_unique_id`) · C2 RFM scoring (NTILE) · C3 monthly cohort retention |
| **Regional** | G1 state GMV/orders ranking · G2 state late rate + rank · G3 customer vs seller concentration by state |
| **Category** | K1 top categories + share · K2 top-3 sellers per category (ROW_NUMBER) · K3 category month-over-month change (LAG/LEAD) |

Covers: SELECT/WHERE/GROUP BY/HAVING, INNER/LEFT JOIN, CASE, subqueries, CTEs, RANK/DENSE_RANK/ROW_NUMBER, LAG/LEAD, conditional aggregation, date functions, cohort, rankings, segmentation, regional, delivery.

---

## 8. Files I plan to create (J)

| Phase | Files |
|---|---|
| 0 (this pack) | `00_Blueprint.md`, `Decision_Log.md`, `requirements.txt`, `.gitignore`, 4 × `01_Business_Understanding/*.md`, `02_Data/Dataset_Inventory.md`, `03_Database/07_ER_Diagram/ER_Diagram.md` |
| 1 | `05_Python/src/{config,db,metrics}.py`, `01_Data_Exploration.ipynb` |
| 2 | `01_Create_Schemas.sql`, `02_Create_Raw_Tables.sql`, `02b_Load_Raw_Data.sql`, `Data_Dictionary.xlsx` |
| 3 | `03_Create_Staging_Tables.sql`, `06_Data_Validation.sql`, `02_Data_Cleaning.ipynb` |
| 4 | `04_Create_Analytics_Tables.sql`, `05_Create_Indexes.sql` |
| 5 | 7 analysis `.sql` files, `SQL_Documentation.md` |
| 6–8 | Notebooks 03–07, `Notebook_Documentation.md` |
| 9 | `Dashboard_Design.md`, `DAX_Measures.md`, `KPI_Dictionary.md`, `PowerQuery_Import_Guide.md` (+ you produce `Marketplace_Dashboard.pbix`) |
| 10 | `Management_Report.md`, `Scenario_Analysis.xlsx`, `Operational_Action_Plan.xlsx` |
| 11 | `README.md`, `Project_Presentation.md`, `Resume_Bullets.md` |

---

## 9. Known limits (stated up front)

- No cost, commission or margin data → **no profit analysis**. Order value ≠ profit.
- `freight_value` is what the customer was charged, **not** logistics cost.
- Delayed/cancelled order value is **exposure**, not lost revenue.
- Data is a historical, anonymised sample; findings describe this dataset, not today's market.
- Association ≠ causation in all hypothesis tests.
