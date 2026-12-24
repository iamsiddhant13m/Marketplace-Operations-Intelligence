-- =====================================================================
-- Exposure_Analysis.sql  (Module G: Exposure & Opportunities)
-- EXPOSURE = order value connected to a problem (cancelled, unavailable, late).
-- It is NOT lost revenue and NOT profit: a late order was still delivered and paid;
-- a cancelled order may have been refunded or re-bought elsewhere.
-- Item basis = SUM(price). Cancelled/unavailable item value is UNDERSTATED because many of
-- those orders have no item rows (D-010), so payment value is shown beside it.
-- Notes per query: Question / Logic / Grain / Label / Check / Limits.
-- =====================================================================
USE marketplace_analytics;

-- ---------------------------------------------------------------------
-- E1  Exposure summary
-- Question: How much order value is tied to cancellations, unavailability and late delivery? (Q7)
-- Logic   : One row per problem type from fact_orders (order grain, no fan-out).
-- Grain   : order.
-- Label   : EXPOSURE (derived from observed values).
-- Check   : problem types do not overlap (late orders are delivered; cancelled are not).
-- Limits  : See header. pct_of_gmv uses item value of orders with items.
-- ---------------------------------------------------------------------
SELECT exposure_type, orders, ROUND(item_value, 2) AS item_value, ROUND(payment_value, 2) AS payment_value,
       ROUND(100 * item_value / (SELECT SUM(item_value) FROM fact_orders), 3) AS item_value_pct_of_gmv
FROM (
    SELECT '1) Cancelled' AS exposure_type, COUNT(*) AS orders, SUM(item_value) AS item_value, SUM(payment_value_total) AS payment_value
    FROM fact_orders WHERE is_cancelled = 1
    UNION ALL
    SELECT '2) Unavailable', COUNT(*), SUM(item_value), SUM(payment_value_total)
    FROM fact_orders WHERE is_unavailable = 1
    UNION ALL
    SELECT '3) Delivered late (any)', COUNT(*), SUM(item_value), SUM(payment_value_total)
    FROM fact_orders WHERE is_late = 1
    UNION ALL
    SELECT '4) Delivered 8+ days late', COUNT(*), SUM(item_value), SUM(payment_value_total)
    FROM fact_orders WHERE is_late = 1 AND delay_days >= 8
    UNION ALL
    SELECT '5) Delivered late AND rated 1-2 stars', COUNT(*), SUM(item_value), SUM(payment_value_total)
    FROM fact_orders WHERE is_late = 1 AND review_score_latest <= 2
) x
ORDER BY exposure_type;

-- ---------------------------------------------------------------------
-- E2  Exposure by customer state
-- Question: Where is the exposure concentrated?
-- Logic   : Per state: late-delivered item value + cancelled item value (same basis, added).
-- Grain   : state (order's own ship-to state).
-- Label   : EXPOSURE; rates = Derived.
-- Check   : sum of late_item_value = E1 row 3; sum of cancelled_item_value = E1 row 1.
-- Limits  : Big states show big exposure simply because they sell more; use late_pct to compare risk.
-- ---------------------------------------------------------------------
SELECT customer_state AS state,
       COUNT(is_late) AS delivered_measured,
       SUM(is_late) AS late_orders,
       ROUND(100 * SUM(is_late) / NULLIF(COUNT(is_late), 0), 2) AS late_pct,
       ROUND(SUM(CASE WHEN is_late = 1 THEN item_value END), 2) AS late_item_value,
       SUM(is_cancelled) AS cancelled_orders,
       ROUND(SUM(CASE WHEN is_cancelled = 1 THEN item_value END), 2) AS cancelled_item_value,
       ROUND(COALESCE(SUM(CASE WHEN is_late = 1 THEN item_value END), 0)
           + COALESCE(SUM(CASE WHEN is_cancelled = 1 THEN item_value END), 0), 2) AS exposure_item_value
FROM fact_orders
GROUP BY customer_state
ORDER BY exposure_item_value DESC;

-- ---------------------------------------------------------------------
-- E3  Exposure by product category (top 20)
-- Question: Which categories carry the most late/cancelled value?
-- Logic   : Item-level: sum item price inside late or cancelled orders, per category;
--           share of the category's own GMV shows how exposed it is.
-- Grain   : item, grouped to category.
-- Label   : EXPOSURE.
-- Check   : across ALL categories, late value = E1 row 3 item value.
-- Limits  : A category with items in a late order is counted for that item's price only.
-- ---------------------------------------------------------------------
SELECT p.category_en,
       ROUND(SUM(i.price), 2) AS category_gmv,
       ROUND(SUM(CASE WHEN o.is_late = 1 THEN i.price END), 2) AS late_item_value,
       ROUND(SUM(CASE WHEN o.is_cancelled = 1 THEN i.price END), 2) AS cancelled_item_value,
       ROUND(100 * (COALESCE(SUM(CASE WHEN o.is_late = 1 THEN i.price END), 0)
                  + COALESCE(SUM(CASE WHEN o.is_cancelled = 1 THEN i.price END), 0)) / SUM(i.price), 2) AS exposed_pct_of_category_gmv
FROM fact_order_items i
JOIN fact_orders o ON o.order_id = i.order_id
JOIN dim_product p ON p.product_key = i.product_key
GROUP BY p.category_en
ORDER BY COALESCE(SUM(CASE WHEN o.is_late = 1 THEN i.price END), 0)
       + COALESCE(SUM(CASE WHEN o.is_cancelled = 1 THEN i.price END), 0) DESC
LIMIT 20;

-- ---------------------------------------------------------------------
-- E4  Exposure by month
-- Question: When did exposure spike?
-- Logic   : Per purchase month: late-delivered and cancelled item value.
-- Grain   : month.
-- Label   : EXPOSURE.
-- Check   : monthly sums add up to E1 rows 1 and 3 (orders with a purchase date).
-- Limits  : Solid window is 2017-01 to 2018-08 (D-011).
-- ---------------------------------------------------------------------
SELECT d.month_label,
       SUM(f.is_late) AS late_orders,
       ROUND(SUM(CASE WHEN f.is_late = 1 THEN f.item_value END), 2) AS late_item_value,
       SUM(f.is_cancelled) AS cancelled_orders,
       ROUND(SUM(CASE WHEN f.is_cancelled = 1 THEN f.item_value END), 2) AS cancelled_item_value,
       IF(d.month_label BETWEEN '2017-01' AND '2018-08', 'yes', 'no (sparse)') AS in_solid_window
FROM fact_orders f
JOIN dim_date d ON d.date_key = f.purchase_date_key
GROUP BY d.month_label
ORDER BY d.month_label;
