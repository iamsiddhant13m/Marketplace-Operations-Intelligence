# Project Charter

| | |
|---|---|
| **Project** | Marketplace Operations & Profitability Intelligence: Identifying Revenue Leakage and Fulfilment Bottlenecks |
| **Analyst** | Sid |
| **Type** | Portfolio project simulating a Business Analyst assignment |
| **Status** | Draft v1, awaiting approval |
| **Data** | Olist Brazilian E-Commerce Public Dataset (Kaggle), 9 CSVs, ~100K orders |

## 1. Purpose
Turn raw marketplace data into decision-ready intelligence on revenue exposure and fulfilment bottlenecks, and deliver it as a database, SQL/Python analysis, Power BI dashboard, and management recommendations.

## 2. Objectives
1. Build a three-layer MySQL warehouse (raw → staging → analytics) with a star schema and no join fan-out.
2. Answer the 10 management questions (see `Business_Questions.md`) across seven modules.
3. Test five hypotheses (H1–H5) with appropriate statistics and honest limitations.
4. Deliver a five-page Power BI dashboard (specification + model; .pbix built by analyst).
5. Produce prioritised recommendations with evidence, KPIs and labelled scenarios.
6. Package everything as an interview-defensible portfolio.

## 3. Deliverables
Database scripts · 24 SQL queries · 7 Python notebooks · Power BI model/DAX/spec/.pbix · Management report · Scenario & action-plan workbooks · README, presentation, resume bullets · Decision log.

## 4. Scope
- **In:** modules A–G; Brazil-wide marketplace data; state-level regional analysis.
- **Out:** profit/margin, logistics cost, causal inference, forecasting, ML models.

## 5. Stakeholders (simulated)
Marketplace Operations lead · BI team · Seller Management · Logistics/Delivery · Category Management · Executive sponsor.

## 6. Assumptions
- The dataset is a representative operational extract.
- `price` reflects item sale value; `freight_value` is the freight charged to the customer.
- Estimated delivery date is the promise shown to the customer.
- Status values in `order_status` are final as of extraction.

## 7. Constraints
- No cost, commission or margin data.
- Historical, anonymised data; findings describe this dataset only.
- Power BI Desktop is Windows-only; .pbix must be built on the analyst's machine.

## 8. Risks & mitigations

| Risk | Mitigation |
|---|---|
| Join fan-out inflates GMV | Fixed grains; aggregate to order level first; reconciliation checks in Phase 4 |
| `customer_id` mistaken for a person | Always use `customer_unique_id`; documented in KPI dictionary |
| Multiple reviews per order | Latest-review rule; all reviews kept in `fact_reviews` |
| Over-reading p-values with ~100K rows | Report effect sizes; interpret practical significance |
| Exposure mistaken for loss | Labelling rule; wording reviewed in Phase 10 |
| Scope creep | Phase gates with explicit approval |

## 9. Success criteria
- KPIs reconcile across SQL, Python and Power BI.
- Every reported figure traces to a script that ran on real data.
- Recommendations include all seven required fields.
- Analyst can explain every design choice in an interview.

## 10. Approach
Phased delivery (0–11) with a confirmation gate after each phase; see `00_Blueprint.md` §6.
