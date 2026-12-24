# Dashboard Design (5 pages, 16:9)

**Audience:** an operations / marketplace manager. **Question each page answers** is its title. Chart titles state the finding in words. Every page has a footer: *"Source: Olist public dataset (Brazil), 2016-2018. Exposure is not lost revenue. GMV excludes freight and is not profit."*
**Canvas:** 1280 x 720. **Theme:** import `theme.json` (View -> Themes -> Browse). **Fonts:** Segoe UI. **Colours:** blue = normal, orange = late/problem, red = cancelled, grey = context.
**Global slicers** (sync across pages 1-4): Month range (dim_date[month_label], with page filter `in_solid_window = Yes` on trend visuals), State (fact_orders[customer_state]).

## Page 1 - Executive Overview: "How is the marketplace doing and where are the problems?"
- KPI cards (top row): GMV, Orders, AOV, Late Rate, Cancel Rate, Avg Review Score.
- Line + columns: GMV by month (solid window) with MoM % in tooltip.
- Card row "Exposure (not lost revenue)": Late Item Value (Exposure), Cancelled Item Value (Exposure), Late Exposure % of GMV.
- Bar: top 10 states by GMV.
- Text box: 3 headline findings (copy from `07_Business_Recommendations/Business_Insights.md`, ranks 1-3).

## Page 2 - Revenue and Orders: "What sells, how do customers pay, how do orders end?"
- Column: GMV by month. Bar: top 10 categories by GMV share (`[GMV Share %]`).
- Donut or bar: payment type by `[Payment Share %]`.
- Bar: order status counts (Orders by fact_orders[order_status]).
- Table: category, GMV, Freight To Price % (top 15 by GMV). Tooltip note: freight is charged, not cost.
- Line: Cancel Rate by month (solid window).

## Page 3 - Delivery and Fulfilment: "How often are we late and what does it cost us?"
- Cards: Late Rate, Avg Delivery Days, Avg Promised Days.
- Line: Late Rate by month with the marketplace late rate as a constant line.
- Bar: Late Rate by state (top 12), sorted descending, orange when above `[Marketplace Late Rate]`.
- Column: review score by delay group (use a calculated column `delay_group` on fact_orders or the matrix below).
- Scenario panel (clearly boxed, title "Scenario - not a forecast"): slicer for `Target Late Rate`, cards `[Late Orders Avoided (Scenario)]` and `[Exposure No Longer Late (Scenario)]`.

## Page 4 - Sellers and Categories: "Which sellers need attention first?"
- Cards: Active Sellers, share of GMV held by top 5% of sellers (type this as text from query S4: it is a fixed fact, not a measure).
- Scatter: x = seller_segments[seller_orders], y = seller_segments[late_pct], colour = seller_segments[reliability] (Reliable green / Watch orange / At risk red).
- Table: seller_segments filtered to segment "1) Fix first" and "2) Coach", columns seller_id, seller_state, seller_orders, late_orders, late_pct, avg_review_score; sorted by late_orders.
- Bar: GMV by segment (seller_segments[gmv]).

## Page 5 - Customers and Regions: "Who comes back and where are they?"
- Cards: Customers, Repeat Customers, Repeat Rate.
- Bar: customers by number of purchases (build a small calculated table from query C1 or type it as a text note).
- Map or filled map: GMV by state (use dim_geography[state]; if the map does not recognise "SP", use a bar chart - Brazil state codes work in Bing maps only with the country name added).
- Matrix: macro_region x (GMV, Late Rate, Avg Review Score).
- Text note: one-time high-value lapsed customers (from `C2`): 21,039 customers, win-back is a Scenario.

## Interaction and polish
- Turn off cross-filtering from KPI cards. Add a tooltip page for the month line (Orders, GMV, Late Rate).
- Use the same sort order for every state bar. Show data labels only on bars with fewer than 12 items.
- Alt text on every visual; contrast check: dark text on white, no text smaller than 10 pt.
- Add a **"Definitions"** button/text box listing the label rules (Observed / Derived / Exposure / Scenario).

## What this dashboard does not show (and must say if asked)
Profit, logistics cost, refund status and the cause of delays: **Not computable** from this dataset.
