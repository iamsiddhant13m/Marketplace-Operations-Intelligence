# Marketplace Operations Intelligence: late deliveries on Olist

A business analytics project on the public Olist Brazilian e-commerce dataset (about 100K orders, 2016 to 2018).

**Question:** where does the marketplace lose value, and what should operations fix first?
**Answer:** late deliveries. 6.77% of delivered orders arrive after the promised date, and those orders get much lower review scores.

## Key findings

| Finding | Number | Label |
|---|---|---|
| GMV (item price, excl. freight) | R$ 13,591,643.70 | Observed |
| Orders | 99,441 | Observed |
| Late rate | 6.77% (6,534 of 96,470 delivered) | Derived |
| Review score, on time vs 15+ days late | 4.29 vs 1.72 | Derived (association) |
| Order value in late orders | R$ 985.9K, 7.25% of GMV | Exposure (not lost revenue) |
| Worst states by late rate | AL 21.4%, MA 17.4%, SE 15.2% | Derived |
| Top 10% of scored sellers | 49.9% of scored late orders | Derived |

Profit and logistics cost are not computable: the dataset has no cost data.

## Dashboard

`07_Web_Dashboard/Marketplace_Delivery_Review.html` is a three-page interactive report: question and evidence, solution (what-if target, charts, data model), and an action plan tree. Open it in a browser (needs internet for the chart library). Its numbers are checked against the SQL and Python results on load.

## How it was built

| Folder | Content |
|---|---|
| `03_Database` | MySQL scripts: raw, staging and analytics (star schema) layers |
| `04_SQL_Analysis` | 25 analysis queries and a 17-check reconciliation |
| `05_Python` | exploration, EDA, 5 hypothesis tests, seller and customer segmentation, business insights |
| `06_PowerBI` | Power Query, DAX measures and build guide (the .pbix is not included) |
| `07_Business_Recommendations` | insights, action plan and scenario workbook |
| `Decision_Log.md` | every definition and decision, with reasons |

Checks: 17 SQL reconciliation checks and 22 SQL-vs-pandas checks, all passing.

## Data

The raw CSVs are not included. Download the dataset from Kaggle ("Brazilian E-Commerce Public Dataset by Olist") and follow its licence.
