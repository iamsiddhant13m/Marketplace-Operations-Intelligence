-- =====================================================================
-- SQL_Reconciliation.sql
-- Proves the analysis queries tie back to each other. Every line must say PASS.
-- Expected values are computed live (not typed in), so this works on any data.
-- =====================================================================
USE marketplace_analytics;

SELECT check_name, expected, actual, IF(ABS(expected - actual) < 0.005, 'PASS', 'FAIL') AS result FROM (
  SELECT 'R1 headline GMV = sum of item price' AS check_name,
         (SELECT SUM(price) FROM fact_order_items) AS expected,
         (SELECT SUM(item_value) FROM fact_orders WHERE has_items = 1) AS actual
  UNION ALL SELECT 'R2 monthly GMV adds up to headline (orders with a purchase date)',
         (SELECT SUM(item_value) FROM fact_orders WHERE has_items = 1 AND purchase_date_key IS NOT NULL),
         (SELECT SUM(gmv) FROM (SELECT SUM(f.item_value) AS gmv FROM fact_orders f JOIN dim_date d ON d.date_key = f.purchase_date_key WHERE f.has_items = 1 GROUP BY d.month_label) m)
  UNION ALL SELECT 'R3 payment-mix value = all payments',
         (SELECT SUM(payment_value) FROM fact_payments),
         (SELECT SUM(v) FROM (SELECT SUM(payment_value) AS v FROM fact_payments GROUP BY payment_type) t)
  UNION ALL SELECT 'R4 category freight (all categories) = total freight',
         (SELECT SUM(freight_value) FROM fact_order_items),
         (SELECT SUM(f) FROM (SELECT SUM(i.freight_value) AS f FROM fact_order_items i JOIN dim_product p ON p.product_key = i.product_key GROUP BY p.category_en) t)
  UNION ALL SELECT 'O1 status counts add up to all orders',
         (SELECT COUNT(*) FROM fact_orders),
         (SELECT SUM(n) FROM (SELECT COUNT(*) AS n FROM fact_orders GROUP BY order_status) t)
  UNION ALL SELECT 'O2 monthly orders = orders with a purchase date',
         (SELECT COUNT(*) FROM fact_orders WHERE purchase_date_key IS NOT NULL),
         (SELECT SUM(n) FROM (SELECT COUNT(*) AS n FROM fact_orders f JOIN dim_date d ON d.date_key = f.purchase_date_key GROUP BY d.month_label) t)
  UNION ALL SELECT 'D3 delay buckets add up to orders measured (D1)',
         (SELECT COUNT(is_late) FROM fact_orders),
         (SELECT SUM(n) FROM (SELECT COUNT(*) AS n FROM fact_orders WHERE is_late IS NOT NULL
                              GROUP BY CASE WHEN delay_days <= -8 THEN 1 WHEN delay_days BETWEEN -7 AND -1 THEN 2 WHEN delay_days = 0 THEN 3
                                            WHEN delay_days BETWEEN 1 AND 3 THEN 4 WHEN delay_days BETWEEN 4 AND 7 THEN 5
                                            WHEN delay_days BETWEEN 8 AND 14 THEN 6 ELSE 7 END) t)
  UNION ALL SELECT 'D4 delay groups add up to measured orders that have a review',
         (SELECT COUNT(*) FROM fact_orders WHERE is_late IS NOT NULL AND review_score_latest IS NOT NULL),
         (SELECT SUM(n) FROM (SELECT COUNT(*) AS n FROM fact_orders WHERE is_late IS NOT NULL AND review_score_latest IS NOT NULL
                              GROUP BY CASE WHEN delay_days <= 0 THEN 1 WHEN delay_days BETWEEN 1 AND 3 THEN 2 WHEN delay_days BETWEEN 4 AND 7 THEN 3
                                            WHEN delay_days BETWEEN 8 AND 14 THEN 4 ELSE 5 END) t)
  UNION ALL SELECT 'S1/S4 seller GMV (all sellers) = headline GMV',
         (SELECT SUM(price) FROM fact_order_items),
         (SELECT SUM(g) FROM (SELECT SUM(price) AS g FROM fact_order_items GROUP BY seller_key) t)
  UNION ALL SELECT 'G1 state GMV adds up to headline GMV',
         (SELECT SUM(item_value) FROM fact_orders WHERE has_items = 1),
         (SELECT SUM(g) FROM (SELECT SUM(item_value) AS g FROM fact_orders WHERE has_items = 1 GROUP BY customer_state) t)
  UNION ALL SELECT 'G3 supply-side (seller state) GMV = headline GMV',
         (SELECT SUM(price) FROM fact_order_items),
         (SELECT SUM(g) FROM (SELECT SUM(i.price) AS g FROM fact_order_items i JOIN dim_seller s ON s.seller_key = i.seller_key GROUP BY s.state) t)
  UNION ALL SELECT 'K1 category GMV (all categories) = headline GMV',
         (SELECT SUM(price) FROM fact_order_items),
         (SELECT SUM(g) FROM (SELECT SUM(i.price) AS g FROM fact_order_items i JOIN dim_product p ON p.product_key = i.product_key GROUP BY p.category_en) t)
  UNION ALL SELECT 'C1 customers = people with at least one non-cancelled purchase',
         (SELECT COUNT(DISTINCT customer_key) FROM fact_orders WHERE is_cancelled = 0 AND is_unavailable = 0),
         (SELECT COUNT(*) FROM (SELECT customer_key FROM fact_orders WHERE is_cancelled = 0 AND is_unavailable = 0 GROUP BY customer_key) t)
  UNION ALL SELECT 'D1 late orders = sum of is_late (re-count from dates)',
         (SELECT COUNT(*) FROM fact_orders WHERE is_delivered = 1 AND delivered_customer_at IS NOT NULL AND DATE(delivered_customer_at) > estimated_delivery_date),
         (SELECT SUM(is_late) FROM fact_orders)
  UNION ALL SELECT 'E2 state late item value = all late orders item value',
         (SELECT SUM(item_value) FROM fact_orders WHERE is_late = 1),
         (SELECT SUM(v) FROM (SELECT SUM(CASE WHEN is_late = 1 THEN item_value END) AS v FROM fact_orders GROUP BY customer_state) t)
  UNION ALL SELECT 'E4 monthly late item value = all late orders item value (with purchase date)',
         (SELECT SUM(item_value) FROM fact_orders WHERE is_late = 1 AND purchase_date_key IS NOT NULL),
         (SELECT SUM(v) FROM (SELECT SUM(CASE WHEN f.is_late = 1 THEN f.item_value END) AS v FROM fact_orders f JOIN dim_date d ON d.date_key = f.purchase_date_key GROUP BY d.month_label) t)
  UNION ALL SELECT 'E3 late item value over ALL categories = late orders item value',
         (SELECT SUM(price) FROM fact_order_items i JOIN fact_orders o ON o.order_id = i.order_id WHERE o.is_late = 1),
         (SELECT SUM(v) FROM (SELECT SUM(CASE WHEN o.is_late = 1 THEN i.price END) AS v FROM fact_order_items i JOIN fact_orders o ON o.order_id = i.order_id JOIN dim_product p ON p.product_key = i.product_key GROUP BY p.category_en) t)
) t;
