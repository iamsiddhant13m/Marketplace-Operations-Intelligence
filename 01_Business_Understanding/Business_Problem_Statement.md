# Business Problem Statement

## Situation
A (simulated) e-commerce marketplace is seeing growing order volumes. Growth in orders, though, doesn't guarantee healthy operations: sellers fulfil orders, carriers deliver them, and customers react through reviews and repeat purchases.

## Problem
Management lacks a single, trustworthy view of where order value is exposed to operational failure. Specifically:
- Some orders are **cancelled or unavailable** and never complete.
- Some delivered orders arrive **after the promised date**, which may hurt customer reviews and repeat buying.
- Fulfilment quality likely **varies by seller, region and product category**, but nobody can see which combinations matter most.
- Customers pay **freight** on top of item value; it's unclear where freight is disproportionately high relative to item value.

## Why it matters
- Delays and cancellations are the operational levers management can actually act on (seller management, carrier/region focus, delivery-promise setting).
- Without evidence, effort goes to the loudest problem rather than the largest one.

## Decisions this project should support
1. Which sellers need performance management or onboarding support?
2. Which high-GMV regions need fulfilment attention?
3. Are delivery promises (estimated dates) realistic by region?
4. Which categories carry high freight burden, and does it merit review?
5. Where might retention efforts focus (repeat vs one-time customers)?

## Scope of the analysis
**In scope:** order, item, payment, review, customer, seller, product and geography data from the Olist public dataset; seven modules A–G (revenue, orders, delivery, sellers, customers, regions, exposure).
**Out of scope:** profit/margin, logistics cost, commission, marketing spend, causal attribution, forecasting.

## Key terms (used consistently across the project)

| Term | Definition |
|---|---|
| GMV | Sum of item prices, excluding freight (see Blueprint decision #1) |
| Late delivery | Delivered order where delivered date is after the estimated date (date-level) |
| Cancellation rate | Cancelled orders ÷ total orders |
| **Revenue exposure** | Order value *associated with* a cancelled or late order. **Not** lost revenue. |
| Repeat customer | `customer_unique_id` with 2+ distinct orders |

## Value-labelling rule (applies to every number we report)

| Label | Meaning | Example |
|---|---|---|
| **Observed** | Directly in the data | Number of cancelled orders |
| **Derived** | Calculated from observed fields by a stated formula | On-time rate |
| **Estimated exposure** | Observed value at risk under a stated definition | GMV on late orders |
| **Scenario** | Hypothetical, assumptions stated | "If late rate fell by X points…" |
| **Not computable** | Needs data we don't have | Profit, logistics cost |

## Success criteria
- All seven modules answered from actual data, reproducible from scripts.
- KPIs agree across SQL, Python and Power BI.
- Recommendations carry evidence, KPI and limitations; scenarios are clearly hypothetical.
