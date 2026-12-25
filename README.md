# Marketplace Operations Intelligence

**Where does an online marketplace lose value, and what should operations fix first?**
An end-to-end business analytics project on the public Olist Brazilian e-commerce dataset (about 100,000 orders, 2016 to 2018): MySQL warehouse, SQL analysis, Python statistics, and an interactive dashboard.

**Live dashboard:** https://iamsiddhant13m.github.io/Marketplace-Operations-Intelligence/07_Web_Dashboard/Marketplace_Delivery_Review.html

![Dashboard: question and evidence](docs/images/dashboard_1_question_and_evidence.png)

## The answer in 30 seconds

Late deliveries are the main leak. 6.77% of delivered orders arrive after the promised date, and those orders get far lower reviews.

| Finding | Number | Label |
|---|---|---|
| GMV (item price, excl. freight) | R$ 13,591,643.70 | Observed |
| Orders | 99,441 | Observed |
| Late rate | 6.77% (6,534 of 96,470 delivered) | Derived |
| Review score, on time vs 15+ days late | 4.29 vs 1.72 (effect size: large) | Derived, association |
| Order value tied to late orders | R$ 985.9K, 7.25% of GMV | Exposure, not lost revenue |
| Worst states by late rate | AL 21.4%, MA 17.4%, SE 15.2% | Derived |
| Top 10% of scored sellers | 49.9% of scored late orders | Derived |

Not computable from this data: profit, logistics cost, refunds, causes of delay. The project says so openly instead of guessing.

## Dashboard pages

| 1. Question and evidence | 2. Solution | 3. Action plan |
|---|---|---|
| ![p1](docs/images/dashboard_1_question_and_evidence.png) | ![p2](docs/images/dashboard_2_solution.png) | ![p3](docs/images/dashboard_3_action_plan.png) |

`07_Web_Dashboard/Marketplace_Delivery_Review.html` is a single self-contained file. Open it in a browser (the chart library loads from a CDN). On load it checks its own totals against the verified SQL and Python results.

## Skills demonstrated

| Area | What the project shows |
|---|---|
| **SQL (MySQL 8)** | Three-layer warehouse (raw, staging, analytics star schema) with keys and indexes; 25 analysis queries using CTEs, window functions (ROW_NUMBER, NTILE), conditional aggregation and HAVING; grain-aware joins that avoid fan-out; a 17-check reconciliation that ties money to the cent |
| **Python** | pandas and NumPy for cleaning and cross-checks; SciPy for 5 hypothesis tests with effect sizes (Mann-Whitney, Kruskal-Wallis, chi-square, Holm correction); seller and customer segmentation; reusable helpers with unit tests; a script that runs every SQL file and compares results to pandas (22 checks) |
| **Analytics thinking** | Clear definitions (GMV, late, exposure), a decision log, every number labelled Observed / Derived / Exposure / Scenario / Not computable, what-if scenarios with stated assumptions |
| **Communication** | A question-to-answer dashboard, an action plan tree, a 30-second talk track |
| **AI-assisted workflow** | Built with Claude as a pair-analyst under strict rules: no invented numbers, every result run and verified locally. See [docs/AI_Workflow.md](docs/AI_Workflow.md) |

## How it fits together

```mermaid
flowchart LR
  A[9 Olist CSVs] --> B[(MySQL raw)]
  B --> C[(staging: typed, flagged)]
  C --> D[(analytics: star schema)]
  D --> E[25 SQL queries + 17 reconciliation checks]
  D --> F[Python: tests, segmentation, scenarios]
  E --> G[Dashboard]
  F --> G
  F --> H[Action plan workbook]
```

## Repository map

| Folder | Content |
|---|---|
| `01_Business_Understanding` | problem statement, business questions, hypothesis register, charter |
| `03_Database` | MySQL scripts for schemas, tables, load, indexes, validation, ER diagram |
| `04_SQL_Analysis` | analysis queries by theme (revenue, orders, delivery, sellers, customers, regions, categories, exposure) and the reconciliation |
| `05_Python` | notebooks (exploration, EDA, hypothesis tests, segmentation, business insights) and `src/` scripts |
| `06_PowerBI` | Power Query, DAX measures, KPI dictionary and build guide (the .pbix itself is not included) |
| `07_Web_Dashboard` | the interactive three-page dashboard |
| `07_Business_Recommendations` | insights and the action plan and scenario workbook |
| `Decision_Log.md` | every definition and decision, with reasons |

## Run it yourself

1. Download the dataset from Kaggle ("Brazilian E-Commerce Public Dataset by Olist") into `02_Data/Raw/`. The data is not in this repo.
2. Install MySQL 8 and run the scripts in `03_Database` in order.
3. `pip install -r requirements.txt`, set `MYSQL_PWD` in your environment, then run `05_Python/src/run_sql_queries.py` and the notebooks in order.

## Limits

- Associations are not causes: the review gap for late orders is observed, not proven causal.
- Exposure is order value tied to a problem. It is not lost revenue or profit.
- Scenario numbers are what-ifs with stated assumptions, not forecasts.
- One public dataset from one marketplace; findings do not transfer automatically elsewhere.

## Data and licence

Code is MIT licensed. The Olist dataset belongs to its publisher and has its own licence on Kaggle; follow it. No raw data is stored here.

Author: Siddhant Mishra · [GitHub](https://github.com/iamsiddhant13m)
