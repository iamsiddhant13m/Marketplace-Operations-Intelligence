-- =====================================================================
-- Revenue_Analysis.sql  (Module A: Revenue & Sales)
-- Each query has 6 notes: Question / Logic / Grain / Label / Check / Limits.
-- Labels: Observed = straight from data; Derived = calculated from observed.
-- GMV = SUM(price), freight NOT included (D-001). Order value is NOT profit.
-- =====================================================================
USE marketplace_analytics;

-- ---------------------------------------------------------------------
-- R1  Headline GMV, AOV
-- Question: How big is the marketplace, and what is a typical order worth?
-- Logic   : Sum item_value (price only) from fact_orders. Two views:
--           all orders with items (headline, D-002) and delivered only.
-- Grain   : one row per order (fact_orders), so no join fan-out.
-- Label   : orders/GMV/freight = Observed; AOV = Derived (GMV / orders with items).
-- Check   : headline GMV must equal SUM(price) in fact_order_items (Part 3 check 3.2).
-- Limits  : GMV is order value, not profit. Freight is what the customer was charged,
--           not what logistics cost. Cancelled/unavailable orders are in the headline.
-- ---------------------------------------------------------------------
SELECT 'All orders with items' AS view_name,
       COUNT(*) AS orders_with_items,
       ROUND(SUM(item_value), 2) AS gmv,
       ROUND(SUM(freight_value), 2) AS freight_charged,
       ROUND(SUM(item_value) / COUNT(*), 2) AS aov_excl_freight,
       ROUND(SUM(item_count) / COUNT(*), 3) AS avg_items_per_order
FROM fact_orders WHERE has_items = 1
UNION ALL
SELECT 'Delivered orders only', COUNT(*), ROUND(SUM(item_value), 2), ROUND(SUM(freight_value), 2),
       ROUND(SUM(item_value) / COUNT(*), 2), ROUND(SUM(item_count) / COUNT(*), 3)
FROM fact_orders WHERE has_items = 1 AND is_delivered = 1;

-- ---------------------------------------------------------------------
-- R2  Monthly GMV and month-over-month growth
-- Question: How is GMV trending?
-- Logic   : Group orders by purchase month; LAG() gives last month's GMV.
-- Grain   : month.
-- Label   : GMV/orders = Observed; mom_growth_pct = Derived.
-- Check   : sum of monthly GMV = R1 headline GMV (orders with a purchase date).
-- Limits  : Only 2017-01 to 2018-08 is a solid window (D-011). Months outside it are
--           sparse, so their growth % is meaningless: see in_solid_window.
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT d.month_label AS month_label,
           COUNT(*) AS orders_with_items,
           SUM(f.item_value) AS gmv
    FROM fact_orders f
    JOIN dim_date d ON d.date_key = f.purchase_date_key
    WHERE f.has_items = 1
    GROUP BY d.month_label
)
SELECT month_label,
       orders_with_items,
       ROUND(gmv, 2) AS gmv,
       ROUND(LAG(gmv) OVER (ORDER BY month_label), 2) AS prev_month_gmv,
       ROUND(100 * (gmv - LAG(gmv) OVER (ORDER BY month_label))
             / NULLIF(LAG(gmv) OVER (ORDER BY month_label), 0), 2) AS mom_growth_pct,
       IF(month_label BETWEEN '2017-01' AND '2018-08', 'yes', 'no (sparse)') AS in_solid_window
FROM monthly
ORDER BY month_label;

-- ---------------------------------------------------------------------
-- R3  Payment-method mix
-- Question: How do customers pay?
-- Logic   : Group payment rows by type; share of total payment value via window SUM.
-- Grain   : payment row (fact_payments). One order can have several rows
--           (e.g. voucher + card), so "orders_using" counts distinct orders.
-- Label   : Observed (counts, values); share = Derived.
-- Check   : total payment_value = SUM(payment_value) in staging (Part 3 check 3.2).
-- Limits  : Payment value includes freight and interest on instalments, so it will not
--           equal GMV. orders_using adds up to more than total orders (mixed payments).
-- ---------------------------------------------------------------------
SELECT payment_type,
       COUNT(*) AS payment_rows,
       COUNT(DISTINCT order_id) AS orders_using,
       ROUND(SUM(payment_value), 2) AS payment_value,
       ROUND(100 * SUM(payment_value) / SUM(SUM(payment_value)) OVER (), 2) AS share_of_value_pct,
       ROUND(AVG(payment_installments), 2) AS avg_installments
FROM fact_payments
GROUP BY payment_type
ORDER BY payment_value DESC;

-- ---------------------------------------------------------------------
-- R4  Freight-to-item-value ratio by category
-- Question: Which categories carry heavy freight relative to what they sell for?
-- Logic   : Item-level join to dim_product; ratio = freight charged / item price.
--           HAVING keeps categories with at least 100 items so ratios are stable.
-- Grain   : item (fact_order_items), grouped to category.
-- Label   : Observed (sums); freight_to_price_pct = Derived.
-- Check   : sum of freight over ALL categories = fact_orders freight total.
-- Limits  : Freight is CHARGED to the customer, not the logistics cost. A high ratio
--           means cheap items or heavy/bulky items, not necessarily bad economics.
-- ---------------------------------------------------------------------
SELECT p.category_en,
       COUNT(*) AS items,
       ROUND(SUM(i.price), 2) AS item_value,
       ROUND(SUM(i.freight_value), 2) AS freight_charged,
       ROUND(100 * SUM(i.freight_value) / SUM(i.price), 2) AS freight_to_price_pct,
       ROUND(AVG(i.price), 2) AS avg_item_price
FROM fact_order_items i
JOIN dim_product p ON p.product_key = i.product_key
GROUP BY p.category_en
HAVING COUNT(*) >= 100
ORDER BY freight_to_price_pct DESC;
