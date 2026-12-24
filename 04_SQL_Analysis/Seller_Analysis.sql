-- =====================================================================
-- Seller_Analysis.sql  (Module D: Seller Performance)
-- Seller x order grain: one seller can have several items in one order, so every query
-- first collapses items to ONE row per (seller, order), then joins to fact_orders.
-- D-017: delivery date and review are ORDER-level. In the 1,278 multi-seller orders each
-- seller shares the same outcome, so S2 also shows a single-seller-orders-only late %.
-- Notes per query: Question / Logic / Grain / Label / Check / Limits.
-- =====================================================================
USE marketplace_analytics;

-- ---------------------------------------------------------------------
-- S1  Top 20 sellers by GMV
-- Question: Who brings the most sales?
-- Logic   : Sum item price per seller; RANK(); share of total GMV.
-- Grain   : seller (from items).
-- Label   : GMV = Observed; share = Derived.
-- Check   : sum of GMV over ALL sellers = SUM(price) of all items.
-- Limits  : GMV counts all order statuses (D-002).
-- ---------------------------------------------------------------------
SELECT RANK() OVER (ORDER BY SUM(i.price) DESC) AS gmv_rank,
       s.seller_id, s.state AS seller_state,
       COUNT(DISTINCT i.order_id) AS orders,
       COUNT(*) AS items,
       ROUND(SUM(i.price), 2) AS gmv,
       ROUND(100 * SUM(i.price) / SUM(SUM(i.price)) OVER (), 2) AS share_of_gmv_pct
FROM fact_order_items i
JOIN dim_seller s ON s.seller_key = i.seller_key
GROUP BY s.seller_key, s.seller_id, s.state
ORDER BY gmv DESC
LIMIT 20;

-- ---------------------------------------------------------------------
-- S2  Seller reliability scorecard (sellers with at least 30 orders)
-- Question: How reliable is each seller?
-- Logic   : CTE collapses items to seller x order, joins order outcomes, then conditional
--           aggregation. cancelled_exposure = the seller's item value in cancelled orders.
-- Grain   : seller.
-- Label   : Derived rates; cancelled_exposure_value = EXPOSURE (not lost revenue).
-- Check   : seller_orders summed over all sellers = distinct (seller, order) pairs.
-- Limits  : Order-level outcome shared across sellers (D-017); see late_pct_single_seller.
--           30-order minimum keeps rates from swinging on tiny samples.
-- ---------------------------------------------------------------------
WITH seller_orders AS (
    SELECT i.seller_key, i.order_id, SUM(i.price) AS seller_gmv
    FROM fact_order_items i
    GROUP BY i.seller_key, i.order_id
)
SELECT s.seller_id, s.state AS seller_state,
       COUNT(*) AS seller_orders,
       ROUND(SUM(so.seller_gmv), 2) AS gmv,
       COUNT(o.is_late) AS delivered_measured,
       SUM(o.is_late) AS late_orders,
       ROUND(100 * SUM(o.is_late) / NULLIF(COUNT(o.is_late), 0), 2) AS late_pct,
       ROUND(100 * SUM(CASE WHEN o.seller_count = 1 THEN o.is_late END)
             / NULLIF(COUNT(CASE WHEN o.seller_count = 1 THEN o.is_late END), 0), 2) AS late_pct_single_seller,
       SUM(o.is_cancelled) AS cancelled_orders,
       ROUND(100 * SUM(o.is_cancelled) / COUNT(*), 2) AS cancel_pct,
       ROUND(SUM(CASE WHEN o.is_cancelled = 1 THEN so.seller_gmv END), 2) AS cancelled_exposure_value,
       ROUND(AVG(o.review_score_latest), 3) AS avg_review_score,
       ROUND(AVG(o.delivery_days), 2) AS avg_delivery_days
FROM seller_orders so
JOIN fact_orders o ON o.order_id = so.order_id
JOIN dim_seller s ON s.seller_key = so.seller_key
GROUP BY s.seller_key, s.seller_id, s.state
HAVING COUNT(*) >= 30
ORDER BY seller_orders DESC;

-- ---------------------------------------------------------------------
-- S3  High-volume, low-reliability sellers
-- Question: Which big sellers cause the most late deliveries? (Q3)
-- Logic   : Rank sellers (30+ orders) into volume quartiles with NTILE(4); keep the top
--           quartile whose late % is above the marketplace late %; rank by the NUMBER of
--           late orders (impact), not just the rate.
-- Grain   : seller.
-- Label   : Derived. A flag for investigation, not a verdict.
-- Check   : marketplace late % used here must equal D1 late_pct.
-- Limits  : Multi-seller order sharing (D-017); quartile cut-offs are relative to this data.
-- ---------------------------------------------------------------------
WITH seller_orders AS (
    SELECT seller_key, order_id FROM fact_order_items GROUP BY seller_key, order_id
), seller_stats AS (
    SELECT so.seller_key,
           COUNT(*) AS seller_orders,
           COUNT(o.is_late) AS delivered_measured,
           SUM(o.is_late) AS late_orders,
           100 * SUM(o.is_late) / NULLIF(COUNT(o.is_late), 0) AS late_pct,
           AVG(o.review_score_latest) AS avg_review_score
    FROM seller_orders so
    JOIN fact_orders o ON o.order_id = so.order_id
    GROUP BY so.seller_key
    HAVING COUNT(*) >= 30
), ranked AS (
    SELECT st.*, NTILE(4) OVER (ORDER BY seller_orders) AS volume_quartile
    FROM seller_stats st
), benchmark AS (
    SELECT 100 * SUM(is_late) / COUNT(is_late) AS marketplace_late_pct FROM fact_orders WHERE is_late IS NOT NULL
)
SELECT DENSE_RANK() OVER (ORDER BY r.late_orders DESC) AS impact_rank,
       s.seller_id, s.state AS seller_state, r.seller_orders,
       r.late_orders, ROUND(r.late_pct, 2) AS late_pct,
       ROUND(b.marketplace_late_pct, 2) AS marketplace_late_pct,
       ROUND(r.avg_review_score, 3) AS avg_review_score
FROM ranked r
CROSS JOIN benchmark b
JOIN dim_seller s ON s.seller_key = r.seller_key
WHERE r.volume_quartile = 4 AND r.late_pct > b.marketplace_late_pct
ORDER BY r.late_orders DESC
LIMIT 25;

-- ---------------------------------------------------------------------
-- S4  GMV concentration across sellers
-- Question: Does a small group of sellers carry most of the GMV?
-- Logic   : Rank sellers by GMV, then add up GMV held by the top 1%, 5%, 10%, 20% of sellers.
-- Grain   : seller.
-- Label   : Derived.
-- Check   : top_100pct_share_pct must be 100.00.
-- Limits  : Concentration is a risk indicator, not a quality judgement.
-- ---------------------------------------------------------------------
WITH seller_gmv AS (
    SELECT seller_key, SUM(price) AS gmv FROM fact_order_items GROUP BY seller_key
), ranked AS (
    SELECT gmv, ROW_NUMBER() OVER (ORDER BY gmv DESC) AS rnk, COUNT(*) OVER () AS n_sellers,
           SUM(gmv) OVER () AS total_gmv
    FROM seller_gmv
)
SELECT MAX(n_sellers) AS sellers,
       ROUND(100 * SUM(CASE WHEN rnk <= CEIL(0.01 * n_sellers) THEN gmv END) / MAX(total_gmv), 2) AS top_1pct_share_pct,
       ROUND(100 * SUM(CASE WHEN rnk <= CEIL(0.05 * n_sellers) THEN gmv END) / MAX(total_gmv), 2) AS top_5pct_share_pct,
       ROUND(100 * SUM(CASE WHEN rnk <= CEIL(0.10 * n_sellers) THEN gmv END) / MAX(total_gmv), 2) AS top_10pct_share_pct,
       ROUND(100 * SUM(CASE WHEN rnk <= CEIL(0.20 * n_sellers) THEN gmv END) / MAX(total_gmv), 2) AS top_20pct_share_pct,
       ROUND(100 * SUM(gmv) / MAX(total_gmv), 2) AS top_100pct_share_pct
FROM ranked;
