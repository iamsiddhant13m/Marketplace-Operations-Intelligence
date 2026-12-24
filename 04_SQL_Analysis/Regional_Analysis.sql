-- =====================================================================
-- Regional_Analysis.sql  (Module F: Regional Intelligence)
-- State = the ORDER's own ship-to state (fact_orders.customer_state, D-022).
-- Notes per query: Question / Logic / Grain / Label / Check / Limits.
-- =====================================================================
USE marketplace_analytics;

-- ---------------------------------------------------------------------
-- G1  State GMV and order ranking
-- Question: Which regions generate the most order value? (Q1)
-- Logic   : Group orders with items by state; RANK; share and cumulative share.
-- Grain   : state.
-- Label   : GMV/orders = Observed; share, AOV = Derived.
-- Check   : sum of state GMV = headline GMV (R1); cumulative share ends at 100.
-- Limits  : GMV follows population and income; a big state is not "better performing".
-- ---------------------------------------------------------------------
SELECT RANK() OVER (ORDER BY SUM(item_value) DESC) AS gmv_rank,
       customer_state AS state,
       COUNT(*) AS orders_with_items,
       ROUND(SUM(item_value), 2) AS gmv,
       ROUND(100 * SUM(item_value) / SUM(SUM(item_value)) OVER (), 2) AS share_of_gmv_pct,
       ROUND(100 * SUM(SUM(item_value)) OVER (ORDER BY SUM(item_value) DESC) / SUM(SUM(item_value)) OVER (), 2) AS cumulative_share_pct,
       ROUND(SUM(item_value) / COUNT(*), 2) AS aov_excl_freight
FROM fact_orders
WHERE has_items = 1
GROUP BY customer_state
ORDER BY gmv DESC;

-- ---------------------------------------------------------------------
-- G2  State late rate and rank
-- Question: Which regions have the most late deliveries? (Q2)
-- Logic   : Late % per state among delivered orders with a date; states with fewer than
--           100 such orders are excluded from the ranking. Gap vs marketplace rate shown.
-- Grain   : state.
-- Label   : Derived.
-- Check   : marketplace_late_pct equals D1 late_pct.
-- Limits  : Delays depend on distance from sellers (mostly in the south-east), not only on
--           carrier quality. Do not read this as a carrier ranking.
-- ---------------------------------------------------------------------
WITH st AS (
    SELECT customer_state AS state,
           COUNT(is_late) AS delivered_measured,
           SUM(is_late) AS late_orders,
           100 * SUM(is_late) / COUNT(is_late) AS late_pct,
           AVG(delivery_days) AS avg_delivery_days,
           AVG(CASE WHEN is_late = 1 THEN delay_days END) AS avg_days_late_when_late
    FROM fact_orders
    WHERE is_late IS NOT NULL
    GROUP BY customer_state
    HAVING COUNT(is_late) >= 100
), bm AS (SELECT 100 * SUM(is_late) / COUNT(is_late) AS marketplace_late_pct FROM fact_orders WHERE is_late IS NOT NULL)
SELECT RANK() OVER (ORDER BY st.late_pct DESC) AS late_rank,
       st.state, st.delivered_measured, st.late_orders,
       ROUND(st.late_pct, 2) AS late_pct,
       ROUND(bm.marketplace_late_pct, 2) AS marketplace_late_pct,
       ROUND(st.late_pct - bm.marketplace_late_pct, 2) AS gap_vs_marketplace_pts,
       ROUND(st.avg_delivery_days, 2) AS avg_delivery_days,
       ROUND(st.avg_days_late_when_late, 2) AS avg_days_late_when_late
FROM st CROSS JOIN bm
ORDER BY late_rank;

-- ---------------------------------------------------------------------
-- G3  Customer vs seller concentration by state
-- Question: Where is demand, and where is supply? How big is the gap?
-- Logic   : Demand side by the order's state; supply side by the SELLER's state.
--           Two separate aggregates joined on state (never joined row-to-row).
-- Grain   : state.
-- Label   : Observed counts; shares = Derived.
-- Check   : demand GMV total = supply GMV total = headline GMV.
-- Limits  : A state with huge demand share and tiny supply share relies on long shipping lanes.
-- ---------------------------------------------------------------------
WITH demand AS (
    SELECT customer_state AS state, COUNT(DISTINCT customer_key) AS customers, SUM(item_value) AS gmv
    FROM fact_orders WHERE has_items = 1 GROUP BY customer_state
), supply AS (
    SELECT s.state, COUNT(DISTINCT s.seller_key) AS sellers, SUM(i.price) AS gmv
    FROM fact_order_items i JOIN dim_seller s ON s.seller_key = i.seller_key GROUP BY s.state
), states AS (
    SELECT state FROM demand UNION SELECT state FROM supply
)
SELECT st.state,
       COALESCE(d.customers, 0) AS customers,
       ROUND(100 * COALESCE(d.gmv, 0) / (SELECT SUM(gmv) FROM demand), 2) AS demand_share_pct,
       COALESCE(s.sellers, 0) AS sellers,
       ROUND(100 * COALESCE(s.gmv, 0) / (SELECT SUM(gmv) FROM supply), 2) AS supply_share_pct,
       ROUND(100 * COALESCE(d.gmv, 0) / (SELECT SUM(gmv) FROM demand)
           - 100 * COALESCE(s.gmv, 0) / (SELECT SUM(gmv) FROM supply), 2) AS demand_minus_supply_pts
FROM states st
LEFT JOIN demand d ON d.state = st.state
LEFT JOIN supply s ON s.state = st.state
WHERE st.state IS NOT NULL
ORDER BY demand_share_pct DESC;
