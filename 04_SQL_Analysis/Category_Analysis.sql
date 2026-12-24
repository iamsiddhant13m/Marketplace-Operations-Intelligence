-- =====================================================================
-- Category_Analysis.sql  (Module A: product categories)
-- English category names from dim_product (2 manual labels flagged, D-015; NULL -> 'unknown').
-- Notes per query: Question / Logic / Grain / Label / Check / Limits.
-- =====================================================================
USE marketplace_analytics;

-- ---------------------------------------------------------------------
-- K1  Top categories by GMV with share
-- Question: Which categories earn the most? (Q6)
-- Logic   : Sum item price per category; RANK; share and cumulative share.
-- Grain   : item, grouped to category.
-- Label   : Observed GMV; shares = Derived.
-- Check   : across ALL categories shares add to 100% and GMV = headline GMV.
-- Limits  : Order counts use COUNT(DISTINCT order_id) because an order can hold many items.
-- ---------------------------------------------------------------------
SELECT RANK() OVER (ORDER BY SUM(i.price) DESC) AS gmv_rank,
       p.category_en,
       COUNT(DISTINCT i.order_id) AS orders,
       COUNT(*) AS items,
       ROUND(SUM(i.price), 2) AS gmv,
       ROUND(100 * SUM(i.price) / SUM(SUM(i.price)) OVER (), 2) AS share_of_gmv_pct,
       ROUND(100 * SUM(SUM(i.price)) OVER (ORDER BY SUM(i.price) DESC) / SUM(SUM(i.price)) OVER (), 2) AS cumulative_share_pct
FROM fact_order_items i
JOIN dim_product p ON p.product_key = i.product_key
GROUP BY p.category_en
ORDER BY gmv DESC
LIMIT 25;

-- ---------------------------------------------------------------------
-- K2  Top 3 sellers inside each of the top 10 categories
-- Question: Who dominates each big category, and how dependent is the category on them?
-- Logic   : GMV per (category, seller); ROW_NUMBER inside each category; keep top 3;
--           show their share of the category.
-- Grain   : category x seller.
-- Label   : Derived.
-- Check   : each category's top-3 shares must be <= 100%.
-- Limits  : A high top-3 share signals supplier dependence, not poor performance.
-- ---------------------------------------------------------------------
WITH cat_seller AS (
    SELECT p.category_en, i.seller_key, SUM(i.price) AS gmv
    FROM fact_order_items i JOIN dim_product p ON p.product_key = i.product_key
    GROUP BY p.category_en, i.seller_key
), cat_tot AS (
    SELECT category_en, SUM(gmv) AS cat_gmv, RANK() OVER (ORDER BY SUM(gmv) DESC) AS cat_rank
    FROM cat_seller GROUP BY category_en
), ranked AS (
    SELECT cs.*, ct.cat_gmv, ct.cat_rank,
           ROW_NUMBER() OVER (PARTITION BY cs.category_en ORDER BY cs.gmv DESC) AS seller_rank
    FROM cat_seller cs JOIN cat_tot ct ON ct.category_en = cs.category_en
)
SELECT r.cat_rank, r.category_en, r.seller_rank, s.seller_id, s.state AS seller_state,
       ROUND(r.gmv, 2) AS seller_gmv_in_category,
       ROUND(100 * r.gmv / r.cat_gmv, 2) AS share_of_category_pct
FROM ranked r
JOIN dim_seller s ON s.seller_key = r.seller_key
WHERE r.cat_rank <= 10 AND r.seller_rank <= 3
ORDER BY r.cat_rank, r.seller_rank;

-- ---------------------------------------------------------------------
-- K3  Month-over-month change for the top 5 categories
-- Question: Which big categories are growing or shrinking?
-- Logic   : Monthly GMV per category (purchase month); LAG for last month; keep top 5
--           categories and the solid window only.
-- Grain   : category x month.
-- Label   : Derived.
-- Check   : monthly sums for a category equal that category's GMV inside the window.
-- Limits  : Month-to-month swings are noisy (promotions such as Nov 2017). Do not over-read one month.
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT p.category_en, d.month_label, SUM(i.price) AS gmv
    FROM fact_order_items i
    JOIN fact_orders o ON o.order_id = i.order_id
    JOIN dim_date d ON d.date_key = o.purchase_date_key
    JOIN dim_product p ON p.product_key = i.product_key
    WHERE d.month_label BETWEEN '2017-01' AND '2018-08'
    GROUP BY p.category_en, d.month_label
), top5 AS (
    SELECT category_en FROM monthly GROUP BY category_en ORDER BY SUM(gmv) DESC LIMIT 5
)
SELECT m.category_en, m.month_label,
       ROUND(m.gmv, 2) AS gmv,
       ROUND(LAG(m.gmv) OVER (PARTITION BY m.category_en ORDER BY m.month_label), 2) AS prev_month_gmv,
       ROUND(100 * (m.gmv - LAG(m.gmv) OVER (PARTITION BY m.category_en ORDER BY m.month_label))
             / NULLIF(LAG(m.gmv) OVER (PARTITION BY m.category_en ORDER BY m.month_label), 0), 2) AS mom_change_pct
FROM monthly m
JOIN top5 t ON t.category_en = m.category_en
ORDER BY m.category_en, m.month_label;
