-- =====================================================================
-- 06_Data_Validation.sql
-- PART 1 - RAW LAYER (Phase 2)
-- Expected numbers come from the Phase 1 profiling run on the real files
-- (02_Data/Processed/phase1_summary.json). Every line must say PASS.
-- Later phases append Part 2 (staging) and Part 3 (analytics).
-- =====================================================================

-- 1.1 Row counts: database vs Phase 1 (CSV)
SELECT 'raw_orders' AS table_name, 99441 AS expected_rows, COUNT(*) AS actual_rows,
       IF(COUNT(*) = 99441, 'PASS', 'FAIL') AS result FROM marketplace_raw.raw_orders
UNION ALL SELECT 'raw_order_items', 112650, COUNT(*), IF(COUNT(*) = 112650, 'PASS', 'FAIL') FROM marketplace_raw.raw_order_items
UNION ALL SELECT 'raw_customers', 99441, COUNT(*), IF(COUNT(*) = 99441, 'PASS', 'FAIL') FROM marketplace_raw.raw_customers
UNION ALL SELECT 'raw_sellers', 3095, COUNT(*), IF(COUNT(*) = 3095, 'PASS', 'FAIL') FROM marketplace_raw.raw_sellers
UNION ALL SELECT 'raw_products', 32951, COUNT(*), IF(COUNT(*) = 32951, 'PASS', 'FAIL') FROM marketplace_raw.raw_products
UNION ALL SELECT 'raw_order_payments', 103886, COUNT(*), IF(COUNT(*) = 103886, 'PASS', 'FAIL') FROM marketplace_raw.raw_order_payments
UNION ALL SELECT 'raw_order_reviews', 99224, COUNT(*), IF(COUNT(*) = 99224, 'PASS', 'FAIL') FROM marketplace_raw.raw_order_reviews
UNION ALL SELECT 'raw_geolocation', 1000163, COUNT(*), IF(COUNT(*) = 1000163, 'PASS', 'FAIL') FROM marketplace_raw.raw_geolocation
UNION ALL SELECT 'raw_category_translation', 71, COUNT(*), IF(COUNT(*) = 71, 'PASS', 'FAIL') FROM marketplace_raw.raw_category_translation;

-- 1.2 Distinct keys: duplicates must have loaded untouched (not removed)
SELECT 'orders: distinct order_id' AS check_name, 99441 AS expected, COUNT(DISTINCT order_id) AS actual,
       IF(COUNT(DISTINCT order_id) = 99441, 'PASS', 'FAIL') AS result FROM marketplace_raw.raw_orders
UNION ALL SELECT 'customers: distinct customer_unique_id', 96096, COUNT(DISTINCT customer_unique_id),
       IF(COUNT(DISTINCT customer_unique_id) = 96096, 'PASS', 'FAIL') FROM marketplace_raw.raw_customers
UNION ALL SELECT 'reviews: distinct review_id (repeats expected)', 98410, COUNT(DISTINCT review_id),
       IF(COUNT(DISTINCT review_id) = 98410, 'PASS', 'FAIL') FROM marketplace_raw.raw_order_reviews
UNION ALL SELECT 'geolocation: distinct zip prefixes', 19015, COUNT(DISTINCT geolocation_zip_code_prefix),
       IF(COUNT(DISTINCT geolocation_zip_code_prefix) = 19015, 'PASS', 'FAIL') FROM marketplace_raw.raw_geolocation;

-- 1.3 Order status counts must equal Phase 1
SELECT order_status,
       COUNT(*) AS actual_orders,
       CASE order_status
            WHEN 'delivered'   THEN 96478 WHEN 'shipped'    THEN 1107
            WHEN 'canceled'    THEN 625   WHEN 'unavailable' THEN 609
            WHEN 'invoiced'    THEN 314   WHEN 'processing'  THEN 301
            WHEN 'created'     THEN 5     WHEN 'approved'    THEN 2 END AS expected_orders
FROM marketplace_raw.raw_orders
GROUP BY order_status
ORDER BY actual_orders DESC;

-- 1.4 Leading zeros kept in zip prefixes (should show rows, e.g. 01046)
SELECT customer_zip_code_prefix, COUNT(*) AS customers
FROM marketplace_raw.raw_customers
WHERE customer_zip_code_prefix LIKE '0%'
GROUP BY customer_zip_code_prefix
ORDER BY customers DESC
LIMIT 5;

-- 1.5 Traceability columns populated for every row (expected: 0 missing)
SELECT SUM(_source_file IS NULL) AS missing_source_file,
       SUM(_loaded_at IS NULL)   AS missing_loaded_at,
       MIN(_src_row_id)          AS first_row_id,
       MAX(_src_row_id)          AS last_row_id   -- should equal 99441
FROM marketplace_raw.raw_orders;


-- =====================================================================
-- PART 2 - STAGING LAYER (Phase 3)
-- Run after 03_Create_Staging_Tables.sql and 03b_Transform_Load_Staging.sql.
-- Expected numbers are the Phase 1 findings on the real files.
-- Every line must say PASS.
-- =====================================================================

-- 2.1 Row counts: staging vs Phase 1 / raw
SELECT 'stg_orders rows' AS check_name, 99441 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_orders) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_orders) = 99441, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'stg_order_items rows' AS check_name, 112650 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_items) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_items) = 112650, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'stg_customers rows' AS check_name, 99441 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_customers) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_customers) = 99441, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'stg_sellers rows' AS check_name, 3095 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_sellers) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_sellers) = 3095, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'stg_products rows' AS check_name, 32951 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_products) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_products) = 32951, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'stg_order_payments rows' AS check_name, 103886 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_payments) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_payments) = 103886, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'stg_order_reviews rows' AS check_name, 99224 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews) = 99224, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'stg_geolocation rows (= distinct zip prefixes)' AS check_name, 19015 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_geolocation) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_geolocation) = 19015, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'stg_category_translation rows (71 + 2 manual)' AS check_name, 73 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_category_translation) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_category_translation) = 73, 'PASS', 'FAIL') AS result;

-- 2.2 Type conversion: nothing turned into NULL by mistake (expected 0 each)
SELECT 'orders: timestamps that failed to convert' AS check_name, 0 AS expected, (SELECT SUM(r.order_purchase_timestamp IS NOT NULL AND s.purchased_at IS NULL) + SUM(r.order_approved_at IS NOT NULL AND s.approved_at IS NULL) + SUM(r.order_delivered_carrier_date IS NOT NULL AND s.delivered_carrier_at IS NULL) + SUM(r.order_delivered_customer_date IS NOT NULL AND s.delivered_customer_at IS NULL) + SUM(r.order_estimated_delivery_date IS NOT NULL AND s.estimated_delivery_date IS NULL) FROM marketplace_raw.raw_orders r JOIN marketplace_staging.stg_orders s ON s._src_row_id = r._src_row_id) AS actual, IF((SELECT SUM(r.order_purchase_timestamp IS NOT NULL AND s.purchased_at IS NULL) + SUM(r.order_approved_at IS NOT NULL AND s.approved_at IS NULL) + SUM(r.order_delivered_carrier_date IS NOT NULL AND s.delivered_carrier_at IS NULL) + SUM(r.order_delivered_customer_date IS NOT NULL AND s.delivered_customer_at IS NULL) + SUM(r.order_estimated_delivery_date IS NOT NULL AND s.estimated_delivery_date IS NULL) FROM marketplace_raw.raw_orders r JOIN marketplace_staging.stg_orders s ON s._src_row_id = r._src_row_id) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'items: shipping_limit dates that failed to convert' AS check_name, 0 AS expected, (SELECT SUM(r.shipping_limit_date IS NOT NULL AND s.shipping_limit_at IS NULL) FROM marketplace_raw.raw_order_items r JOIN marketplace_staging.stg_order_items s ON s._src_row_id = r._src_row_id) AS actual, IF((SELECT SUM(r.shipping_limit_date IS NOT NULL AND s.shipping_limit_at IS NULL) FROM marketplace_raw.raw_order_items r JOIN marketplace_staging.stg_order_items s ON s._src_row_id = r._src_row_id) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'reviews: dates that failed to convert' AS check_name, 0 AS expected, (SELECT SUM(r.review_creation_date IS NOT NULL AND s.created_at IS NULL) + SUM(r.review_answer_timestamp IS NOT NULL AND s.answered_at IS NULL) FROM marketplace_raw.raw_order_reviews r JOIN marketplace_staging.stg_order_reviews s ON s._src_row_id = r._src_row_id) AS actual, IF((SELECT SUM(r.review_creation_date IS NOT NULL AND s.created_at IS NULL) + SUM(r.review_answer_timestamp IS NOT NULL AND s.answered_at IS NULL) FROM marketplace_raw.raw_order_reviews r JOIN marketplace_staging.stg_order_reviews s ON s._src_row_id = r._src_row_id) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'items: price/freight sum differs raw vs staging (in cents)' AS check_name, 0 AS expected, (SELECT ROUND(ABS((SELECT SUM(CAST(price AS DECIMAL(14,2)) + CAST(freight_value AS DECIMAL(14,2))) FROM marketplace_raw.raw_order_items) - (SELECT SUM(price + freight_value) FROM marketplace_staging.stg_order_items)) * 100)) AS actual, IF((SELECT ROUND(ABS((SELECT SUM(CAST(price AS DECIMAL(14,2)) + CAST(freight_value AS DECIMAL(14,2))) FROM marketplace_raw.raw_order_items) - (SELECT SUM(price + freight_value) FROM marketplace_staging.stg_order_items)) * 100)) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'payments: value sum differs raw vs staging (in cents)' AS check_name, 0 AS expected, (SELECT ROUND(ABS((SELECT SUM(CAST(payment_value AS DECIMAL(14,2))) FROM marketplace_raw.raw_order_payments) - (SELECT SUM(payment_value) FROM marketplace_staging.stg_order_payments)) * 100)) AS actual, IF((SELECT ROUND(ABS((SELECT SUM(CAST(payment_value AS DECIMAL(14,2))) FROM marketplace_raw.raw_order_payments) - (SELECT SUM(payment_value) FROM marketplace_staging.stg_order_payments)) * 100)) = 0, 'PASS', 'FAIL') AS result;

-- 2.3 Data-quality flags equal the Phase 1 findings
SELECT 'flag: delivered but no customer delivery date' AS check_name, 8 AS expected, (SELECT SUM(flag_delivered_no_date) FROM marketplace_staging.stg_orders) AS actual, IF((SELECT SUM(flag_delivered_no_date) FROM marketplace_staging.stg_orders) = 8, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'flag: not delivered but has customer delivery date' AS check_name, 6 AS expected, (SELECT SUM(flag_nondelivered_has_date) FROM marketplace_staging.stg_orders) AS actual, IF((SELECT SUM(flag_nondelivered_has_date) FROM marketplace_staging.stg_orders) = 6, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'flag: carrier date before purchase' AS check_name, 166 AS expected, (SELECT SUM(flag_carrier_before_purchase) FROM marketplace_staging.stg_orders) AS actual, IF((SELECT SUM(flag_carrier_before_purchase) FROM marketplace_staging.stg_orders) = 166, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'flag: customer delivery before carrier date' AS check_name, 23 AS expected, (SELECT SUM(flag_customer_before_carrier) FROM marketplace_staging.stg_orders) AS actual, IF((SELECT SUM(flag_customer_before_carrier) FROM marketplace_staging.stg_orders) = 23, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'flag: items with zero freight' AS check_name, 383 AS expected, (SELECT SUM(flag_zero_freight) FROM marketplace_staging.stg_order_items) AS actual, IF((SELECT SUM(flag_zero_freight) FROM marketplace_staging.stg_order_items) = 383, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'flag: payment rows value <= 0' AS check_name, 9 AS expected, (SELECT SUM(flag_nonpositive_value) FROM marketplace_staging.stg_order_payments) AS actual, IF((SELECT SUM(flag_nonpositive_value) FROM marketplace_staging.stg_order_payments) = 9, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'flag: payment type not_defined' AS check_name, 3 AS expected, (SELECT SUM(flag_not_defined_type) FROM marketplace_staging.stg_order_payments) AS actual, IF((SELECT SUM(flag_not_defined_type) FROM marketplace_staging.stg_order_payments) = 3, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'flag: payment installments = 0' AS check_name, 2 AS expected, (SELECT SUM(flag_nonpositive_installments) FROM marketplace_staging.stg_order_payments) AS actual, IF((SELECT SUM(flag_nonpositive_installments) FROM marketplace_staging.stg_order_payments) = 2, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'reviews: latest review per order (rank = 1) = orders reviewed' AS check_name, 98673 AS expected, (SELECT SUM(review_rank_in_order = 1) FROM marketplace_staging.stg_order_reviews) AS actual, IF((SELECT SUM(review_rank_in_order = 1) FROM marketplace_staging.stg_order_reviews) = 98673, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'reviews: older reviews (rank > 1)' AS check_name, 551 AS expected, (SELECT SUM(review_rank_in_order > 1) FROM marketplace_staging.stg_order_reviews) AS actual, IF((SELECT SUM(review_rank_in_order > 1) FROM marketplace_staging.stg_order_reviews) = 551, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'products with no category' AS check_name, 610 AS expected, (SELECT SUM(product_category_name IS NULL) FROM marketplace_staging.stg_products) AS actual, IF((SELECT SUM(product_category_name IS NULL) FROM marketplace_staging.stg_products) = 610, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'products with no weight' AS check_name, 2 AS expected, (SELECT SUM(weight_g IS NULL) FROM marketplace_staging.stg_products) AS actual, IF((SELECT SUM(weight_g IS NULL) FROM marketplace_staging.stg_products) = 2, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'orders without items' AS check_name, 775 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_orders o WHERE NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_order_items i WHERE i.order_id = o.order_id)) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_orders o WHERE NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_order_items i WHERE i.order_id = o.order_id)) = 775, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'orders without payments' AS check_name, 1 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_orders o WHERE NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_order_payments p WHERE p.order_id = o.order_id)) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_orders o WHERE NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_order_payments p WHERE p.order_id = o.order_id)) = 1, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'orders without reviews' AS check_name, 768 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_orders o WHERE NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_order_reviews r WHERE r.order_id = o.order_id)) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_orders o WHERE NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_order_reviews r WHERE r.order_id = o.order_id)) = 768, 'PASS', 'FAIL') AS result;

-- 2.4 Foreign keys: broken links (expected 0), and the known geography gaps
SELECT 'orders -> customers: orphans' AS check_name, 0 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_orders o LEFT JOIN marketplace_staging.stg_customers c ON c.customer_id = o.customer_id WHERE c.customer_id IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_orders o LEFT JOIN marketplace_staging.stg_customers c ON c.customer_id = o.customer_id WHERE c.customer_id IS NULL) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'items -> orders: orphans' AS check_name, 0 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_items i LEFT JOIN marketplace_staging.stg_orders o ON o.order_id = i.order_id WHERE o.order_id IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_items i LEFT JOIN marketplace_staging.stg_orders o ON o.order_id = i.order_id WHERE o.order_id IS NULL) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'items -> products: orphans' AS check_name, 0 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_items i LEFT JOIN marketplace_staging.stg_products p ON p.product_id = i.product_id WHERE p.product_id IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_items i LEFT JOIN marketplace_staging.stg_products p ON p.product_id = i.product_id WHERE p.product_id IS NULL) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'items -> sellers: orphans' AS check_name, 0 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_items i LEFT JOIN marketplace_staging.stg_sellers s ON s.seller_id = i.seller_id WHERE s.seller_id IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_items i LEFT JOIN marketplace_staging.stg_sellers s ON s.seller_id = i.seller_id WHERE s.seller_id IS NULL) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'payments -> orders: orphans' AS check_name, 0 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_payments p LEFT JOIN marketplace_staging.stg_orders o ON o.order_id = p.order_id WHERE o.order_id IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_payments p LEFT JOIN marketplace_staging.stg_orders o ON o.order_id = p.order_id WHERE o.order_id IS NULL) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'reviews -> orders: orphans' AS check_name, 0 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews r LEFT JOIN marketplace_staging.stg_orders o ON o.order_id = r.order_id WHERE o.order_id IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews r LEFT JOIN marketplace_staging.stg_orders o ON o.order_id = r.order_id WHERE o.order_id IS NULL) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'products -> translation: untranslated categories (after manual labels)' AS check_name, 0 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_products p LEFT JOIN marketplace_staging.stg_category_translation t ON t.product_category_name = p.product_category_name WHERE p.product_category_name IS NOT NULL AND t.product_category_name IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_products p LEFT JOIN marketplace_staging.stg_category_translation t ON t.product_category_name = p.product_category_name WHERE p.product_category_name IS NOT NULL AND t.product_category_name IS NULL) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'KNOWN GAP: customer rows with zip prefix not in geolocation' AS check_name, 278 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_customers c LEFT JOIN marketplace_staging.stg_geolocation g ON g.zip_code_prefix = c.zip_code_prefix WHERE g.zip_code_prefix IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_customers c LEFT JOIN marketplace_staging.stg_geolocation g ON g.zip_code_prefix = c.zip_code_prefix WHERE g.zip_code_prefix IS NULL) = 278, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'KNOWN GAP: seller rows with zip prefix not in geolocation' AS check_name, 7 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_sellers s LEFT JOIN marketplace_staging.stg_geolocation g ON g.zip_code_prefix = s.zip_code_prefix WHERE g.zip_code_prefix IS NULL) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_sellers s LEFT JOIN marketplace_staging.stg_geolocation g ON g.zip_code_prefix = s.zip_code_prefix WHERE g.zip_code_prefix IS NULL) = 7, 'PASS', 'FAIL') AS result;

-- 2.5 Format checks (expected 0)
SELECT 'ids that are not 32 characters long (orders, items, customers, sellers, products)' AS check_name, 0 AS expected, (SELECT (SELECT COUNT(*) FROM marketplace_staging.stg_orders WHERE CHAR_LENGTH(order_id) <> 32 OR CHAR_LENGTH(customer_id) <> 32) + (SELECT COUNT(*) FROM marketplace_staging.stg_order_items WHERE CHAR_LENGTH(product_id) <> 32 OR CHAR_LENGTH(seller_id) <> 32) + (SELECT COUNT(*) FROM marketplace_staging.stg_customers WHERE CHAR_LENGTH(customer_unique_id) <> 32) + (SELECT COUNT(*) FROM marketplace_staging.stg_sellers WHERE CHAR_LENGTH(seller_id) <> 32) + (SELECT COUNT(*) FROM marketplace_staging.stg_products WHERE CHAR_LENGTH(product_id) <> 32)) AS actual, IF((SELECT (SELECT COUNT(*) FROM marketplace_staging.stg_orders WHERE CHAR_LENGTH(order_id) <> 32 OR CHAR_LENGTH(customer_id) <> 32) + (SELECT COUNT(*) FROM marketplace_staging.stg_order_items WHERE CHAR_LENGTH(product_id) <> 32 OR CHAR_LENGTH(seller_id) <> 32) + (SELECT COUNT(*) FROM marketplace_staging.stg_customers WHERE CHAR_LENGTH(customer_unique_id) <> 32) + (SELECT COUNT(*) FROM marketplace_staging.stg_sellers WHERE CHAR_LENGTH(seller_id) <> 32) + (SELECT COUNT(*) FROM marketplace_staging.stg_products WHERE CHAR_LENGTH(product_id) <> 32)) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'customers/sellers/geo zip prefixes that are not 5 digits' AS check_name, 0 AS expected, (SELECT (SELECT COUNT(*) FROM marketplace_staging.stg_customers WHERE zip_code_prefix NOT REGEXP '^[0-9]{5}$') + (SELECT COUNT(*) FROM marketplace_staging.stg_sellers WHERE zip_code_prefix NOT REGEXP '^[0-9]{5}$') + (SELECT COUNT(*) FROM marketplace_staging.stg_geolocation WHERE zip_code_prefix NOT REGEXP '^[0-9]{5}$')) AS actual, IF((SELECT (SELECT COUNT(*) FROM marketplace_staging.stg_customers WHERE zip_code_prefix NOT REGEXP '^[0-9]{5}$') + (SELECT COUNT(*) FROM marketplace_staging.stg_sellers WHERE zip_code_prefix NOT REGEXP '^[0-9]{5}$') + (SELECT COUNT(*) FROM marketplace_staging.stg_geolocation WHERE zip_code_prefix NOT REGEXP '^[0-9]{5}$')) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'state codes that are not 2 letters (customers, sellers, geo)' AS check_name, 0 AS expected, (SELECT (SELECT COUNT(*) FROM marketplace_staging.stg_customers WHERE state NOT REGEXP '^[A-Z]{2}$') + (SELECT COUNT(*) FROM marketplace_staging.stg_sellers WHERE state NOT REGEXP '^[A-Z]{2}$') + (SELECT COUNT(*) FROM marketplace_staging.stg_geolocation WHERE state NOT REGEXP '^[A-Z]{2}$')) AS actual, IF((SELECT (SELECT COUNT(*) FROM marketplace_staging.stg_customers WHERE state NOT REGEXP '^[A-Z]{2}$') + (SELECT COUNT(*) FROM marketplace_staging.stg_sellers WHERE state NOT REGEXP '^[A-Z]{2}$') + (SELECT COUNT(*) FROM marketplace_staging.stg_geolocation WHERE state NOT REGEXP '^[A-Z]{2}$')) = 0, 'PASS', 'FAIL') AS result
UNION ALL
SELECT 'review scores outside 1-5' AS check_name, 0 AS expected, (SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews WHERE review_score NOT BETWEEN 1 AND 5) AS actual, IF((SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews WHERE review_score NOT BETWEEN 1 AND 5) = 0, 'PASS', 'FAIL') AS result;

-- 2.6 INFORMATION ONLY: payments vs items + freight, using the aggregate-first rule.
-- Items and payments are each summed to ONE row per order BEFORE joining
-- (joining them row-to-row would multiply rows and inflate every total).
-- Phase 1 (Python, floating point) found: 98665 orders compared, 98276 within 0.01,
-- 98416 within 1.00, 232 paid more by over 1, 17 paid less by over 1.
-- SQL uses exact decimals, so a handful of borderline orders may differ by 1-5.
SELECT COUNT(*)                         AS orders_compared,
       SUM(ABS(d) <= 0.01)              AS within_0_01,
       SUM(ABS(d) <= 1.00)              AS within_1_00,
       SUM(d > 1.00)                    AS paid_more_by_over_1,
       SUM(d < -1.00)                   AS paid_less_by_over_1
FROM (
    SELECT p.pay_total - (i.item_total + i.freight_total) AS d
    FROM (SELECT order_id, SUM(price) AS item_total, SUM(freight_value) AS freight_total
          FROM marketplace_staging.stg_order_items GROUP BY order_id) i
    JOIN (SELECT order_id, SUM(payment_value) AS pay_total
          FROM marketplace_staging.stg_order_payments GROUP BY order_id) p
      ON p.order_id = i.order_id
) x;

-- 2.7 The data-quality log and lineage written by the load script
SELECT table_name, check_name, rows_affected, treatment FROM marketplace_staging.dq_issue_log ORDER BY issue_id;
SELECT source_table, source_rows, target_table, target_rows, note FROM marketplace_staging.etl_run_log ORDER BY log_id;


-- =====================================================================
-- PART 3 - ANALYTICS LAYER (Phase 4)
-- 3.1-3.4 compare analytics vs staging (expected is computed live from staging).
-- 3.5 compares with the fixed Phase 1 numbers from the real data.
-- Every line must say PASS. 3.6 and 3.7 are information only.
-- =====================================================================
USE marketplace_analytics;

-- 3.1 Row counts: analytics vs staging
SELECT check_name, expected, actual, IF(expected = actual, 'PASS', 'FAIL') AS result FROM (
  SELECT 'dim_date (2016-01-01 to 2018-12-31)' AS check_name, 1096 AS expected, (SELECT COUNT(*) FROM dim_date) AS actual
  UNION ALL SELECT 'dim_customer = distinct customer_unique_id',
         (SELECT COUNT(DISTINCT customer_unique_id) FROM marketplace_staging.stg_customers), (SELECT COUNT(*) FROM dim_customer)
  UNION ALL SELECT 'dim_seller',  (SELECT COUNT(*) FROM marketplace_staging.stg_sellers),  (SELECT COUNT(*) FROM dim_seller)
  UNION ALL SELECT 'dim_product', (SELECT COUNT(*) FROM marketplace_staging.stg_products), (SELECT COUNT(*) FROM dim_product)
  UNION ALL SELECT 'dim_geography = all distinct zip prefixes seen anywhere',
         (SELECT COUNT(*) FROM (SELECT zip_code_prefix FROM marketplace_staging.stg_geolocation
                                UNION SELECT zip_code_prefix FROM marketplace_staging.stg_customers
                                UNION SELECT zip_code_prefix FROM marketplace_staging.stg_sellers) z),
         (SELECT COUNT(*) FROM dim_geography)
  UNION ALL SELECT 'fact_orders',      (SELECT COUNT(*) FROM marketplace_staging.stg_orders),         (SELECT COUNT(*) FROM fact_orders)
  UNION ALL SELECT 'fact_order_items', (SELECT COUNT(*) FROM marketplace_staging.stg_order_items),    (SELECT COUNT(*) FROM fact_order_items)
  UNION ALL SELECT 'fact_payments',    (SELECT COUNT(*) FROM marketplace_staging.stg_order_payments), (SELECT COUNT(*) FROM fact_payments)
  UNION ALL SELECT 'fact_reviews',     (SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews),  (SELECT COUNT(*) FROM fact_reviews)
) t;

-- 3.2 Money reconciliation: totals must match staging to the cent
SELECT check_name, expected, actual, IF(expected = actual, 'PASS', 'FAIL') AS result FROM (
  SELECT 'SUM(price): fact_order_items vs staging' AS check_name,
         (SELECT SUM(price) FROM marketplace_staging.stg_order_items) AS expected, (SELECT SUM(price) FROM fact_order_items) AS actual
  UNION ALL SELECT 'SUM(price): fact_orders.item_value vs staging',
         (SELECT SUM(price) FROM marketplace_staging.stg_order_items), (SELECT SUM(item_value) FROM fact_orders)
  UNION ALL SELECT 'SUM(freight): fact_orders vs staging',
         (SELECT SUM(freight_value) FROM marketplace_staging.stg_order_items), (SELECT SUM(freight_value) FROM fact_orders)
  UNION ALL SELECT 'SUM(payment_value): fact_payments vs staging',
         (SELECT SUM(payment_value) FROM marketplace_staging.stg_order_payments), (SELECT SUM(payment_value) FROM fact_payments)
  UNION ALL SELECT 'SUM(payment_value): fact_orders vs staging',
         (SELECT SUM(payment_value) FROM marketplace_staging.stg_order_payments), (SELECT SUM(payment_value_total) FROM fact_orders)
  UNION ALL SELECT 'SUM(item_count) in fact_orders = item rows',
         (SELECT COUNT(*) FROM marketplace_staging.stg_order_items), (SELECT SUM(item_count) FROM fact_orders)
  UNION ALL SELECT 'SUM(payment_count) in fact_orders = payment rows',
         (SELECT COUNT(*) FROM marketplace_staging.stg_order_payments), (SELECT SUM(payment_count) FROM fact_orders)
  UNION ALL SELECT 'SUM(review_count) in fact_orders = review rows',
         (SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews), (SELECT SUM(review_count) FROM fact_orders)
) t;

-- 3.3 Grain and key checks (expected 0 problems)
SELECT check_name, expected, actual, IF(expected = actual, 'PASS', 'FAIL') AS result FROM (
  SELECT 'fact_orders: orders per order_id above 1' AS check_name, 0 AS expected,
         (SELECT COUNT(*) FROM (SELECT order_id FROM fact_orders GROUP BY order_id HAVING COUNT(*) > 1) x) AS actual
  UNION ALL SELECT 'fact_orders: customer_key with no dim_customer row', 0,
         (SELECT COUNT(*) FROM fact_orders f LEFT JOIN dim_customer c ON c.customer_key = f.customer_key WHERE c.customer_key IS NULL)
  UNION ALL SELECT 'fact_orders: customer_zip with no dim_geography row', 0,
         (SELECT COUNT(*) FROM fact_orders f LEFT JOIN dim_geography g ON g.zip_code_prefix = f.customer_zip WHERE f.customer_zip IS NOT NULL AND g.zip_code_prefix IS NULL)
  UNION ALL SELECT 'fact_orders: purchase_date_key with no dim_date row', 0,
         (SELECT COUNT(*) FROM fact_orders f LEFT JOIN dim_date d ON d.date_key = f.purchase_date_key WHERE f.purchase_date_key IS NOT NULL AND d.date_key IS NULL)
  UNION ALL SELECT 'fact_order_items: orphans (order / product / seller)', 0,
         (SELECT COUNT(*) FROM fact_order_items i
            LEFT JOIN fact_orders o ON o.order_id = i.order_id
            LEFT JOIN dim_product p ON p.product_key = i.product_key
            LEFT JOIN dim_seller s ON s.seller_key = i.seller_key
          WHERE o.order_id IS NULL OR p.product_key IS NULL OR s.seller_key IS NULL)
  UNION ALL SELECT 'dim_customer: customer_unique_id duplicates', 0,
         (SELECT COUNT(*) - COUNT(DISTINCT customer_unique_id) FROM dim_customer)
  UNION ALL SELECT 'fact_orders: distinct customer_id = orders (1 customer_id per order)',
         (SELECT COUNT(*) FROM fact_orders), (SELECT COUNT(DISTINCT customer_id) FROM fact_orders)
  UNION ALL SELECT 'fact_orders: distinct customer_key = distinct customer_unique_id',
         (SELECT COUNT(DISTINCT c.customer_unique_id) FROM marketplace_staging.stg_orders o JOIN marketplace_staging.stg_customers c ON c.customer_id = o.customer_id),
         (SELECT COUNT(DISTINCT customer_key) FROM fact_orders)
) t;

-- 3.4 Flag logic checked against staging
SELECT check_name, expected, actual, IF(expected = actual, 'PASS', 'FAIL') AS result FROM (
  SELECT 'orders without items (has_items = 0)' AS check_name,
         (SELECT COUNT(*) FROM marketplace_staging.stg_orders o WHERE NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_order_items i WHERE i.order_id = o.order_id)) AS expected,
         (SELECT COUNT(*) FROM fact_orders WHERE has_items = 0) AS actual
  UNION ALL SELECT 'orders without items must have NULL item_value', 
         (SELECT COUNT(*) FROM fact_orders WHERE has_items = 0), (SELECT COUNT(*) FROM fact_orders WHERE has_items = 0 AND item_value IS NULL)
  UNION ALL SELECT 'orders without payments (payment_count = 0)',
         (SELECT COUNT(*) FROM marketplace_staging.stg_orders o WHERE NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_order_payments p WHERE p.order_id = o.order_id)),
         (SELECT COUNT(*) FROM fact_orders WHERE payment_count = 0)
  UNION ALL SELECT 'orders with a review (has_review = 1)',
         (SELECT COUNT(DISTINCT order_id) FROM marketplace_staging.stg_order_reviews), (SELECT COUNT(*) FROM fact_orders WHERE has_review = 1)
  UNION ALL SELECT 'latest review per order = review_score_latest not null',
         (SELECT COUNT(*) FROM marketplace_staging.stg_order_reviews WHERE review_rank_in_order = 1),
         (SELECT COUNT(*) FROM fact_orders WHERE review_score_latest IS NOT NULL)
  UNION ALL SELECT 'fact_reviews.is_latest_for_order = 1 (one per reviewed order)',
         (SELECT COUNT(DISTINCT order_id) FROM marketplace_staging.stg_order_reviews), (SELECT COUNT(*) FROM fact_reviews WHERE is_latest_for_order = 1)
  UNION ALL SELECT 'is_delivered count',
         (SELECT COUNT(*) FROM marketplace_staging.stg_orders WHERE order_status = 'delivered'), (SELECT SUM(is_delivered) FROM fact_orders)
  UNION ALL SELECT 'is_cancelled count',
         (SELECT COUNT(*) FROM marketplace_staging.stg_orders WHERE order_status = 'canceled'), (SELECT SUM(is_cancelled) FROM fact_orders)
  UNION ALL SELECT 'is_unavailable count',
         (SELECT COUNT(*) FROM marketplace_staging.stg_orders WHERE order_status = 'unavailable'), (SELECT SUM(is_unavailable) FROM fact_orders)
  UNION ALL SELECT 'is_late is NOT NULL only for delivered orders that have a delivery date',
         (SELECT COUNT(*) FROM marketplace_staging.stg_orders WHERE order_status = 'delivered' AND delivered_customer_at IS NOT NULL AND estimated_delivery_date IS NOT NULL),
         (SELECT COUNT(*) FROM fact_orders WHERE is_late IS NOT NULL)
  UNION ALL SELECT 'is_late = 1 count (re-computed from staging dates)',
         (SELECT COUNT(*) FROM marketplace_staging.stg_orders WHERE order_status = 'delivered' AND delivered_customer_at IS NOT NULL AND DATE(delivered_customer_at) > estimated_delivery_date),
         (SELECT COALESCE(SUM(is_late), 0) FROM fact_orders)
  UNION ALL SELECT 'delay_days > 0 agrees with is_late = 1', 0,
         (SELECT COUNT(*) FROM fact_orders WHERE is_late IS NOT NULL AND (delay_days > 0) <> (is_late = 1))
) t;

-- 3.5 Anchors to the REAL Phase 1 numbers (these will only match on the real Olist data)
SELECT check_name, expected, actual, IF(expected = actual, 'PASS', 'FAIL') AS result FROM (
  SELECT 'fact_orders rows (Phase 1: 99,441)' AS check_name, 99441 AS expected, (SELECT COUNT(*) FROM fact_orders) AS actual
  UNION ALL SELECT 'fact_order_items rows (112,650)',  112650, (SELECT COUNT(*) FROM fact_order_items)
  UNION ALL SELECT 'fact_payments rows (103,886)',     103886, (SELECT COUNT(*) FROM fact_payments)
  UNION ALL SELECT 'fact_reviews rows (99,224)',        99224, (SELECT COUNT(*) FROM fact_reviews)
  UNION ALL SELECT 'dim_customer rows (96,096 unique people)', 96096, (SELECT COUNT(*) FROM dim_customer)
  UNION ALL SELECT 'dim_seller rows (3,095)',            3095, (SELECT COUNT(*) FROM dim_seller)
  UNION ALL SELECT 'dim_product rows (32,951)',         32951, (SELECT COUNT(*) FROM dim_product)
  UNION ALL SELECT 'orders without items (775)',          775, (SELECT COUNT(*) FROM fact_orders WHERE has_items = 0)
  UNION ALL SELECT 'orders without payments (1)',           1, (SELECT COUNT(*) FROM fact_orders WHERE payment_count = 0)
  UNION ALL SELECT 'cancelled orders (625)',              625, (SELECT SUM(is_cancelled) FROM fact_orders)
  UNION ALL SELECT 'unavailable orders (609)',            609, (SELECT SUM(is_unavailable) FROM fact_orders)
  UNION ALL SELECT 'delivered orders (96,478)',         96478, (SELECT SUM(is_delivered) FROM fact_orders)
  UNION ALL SELECT 'orders with is_late filled (96,478 delivered - 8 with no date = 96,470)', 96470, (SELECT COUNT(*) FROM fact_orders WHERE is_late IS NOT NULL)
  UNION ALL SELECT 'orders whose latest review exists (98,673)', 98673, (SELECT COUNT(*) FROM fact_orders WHERE review_score_latest IS NOT NULL)
) t;

-- 3.6 INFORMATION ONLY: why we aggregate before joining (fan-out demonstration)
-- Same items table, joined row-to-row with payments, repeats each item row once per payment row.
-- "naive" must be BIGGER than "correct" whenever any order has 2+ payments.
SELECT (SELECT SUM(price) FROM fact_order_items)                                   AS correct_sum_price,
       (SELECT SUM(i.price) FROM fact_order_items i JOIN fact_payments p ON p.order_id = i.order_id) AS naive_sum_price_after_join,
       (SELECT SUM(i.price) FROM fact_order_items i JOIN fact_payments p ON p.order_id = i.order_id)
         - (SELECT SUM(price) FROM fact_order_items)                               AS inflation_if_you_join_wrong;

-- 3.7 INFORMATION ONLY: first KPI preview (Observed / Derived). We re-compute these in Python in Phase 5.
--   total_orders = Observed; gmv_all_statuses = Observed (D-001/D-002); cancel_rate, late_rate = Derived.
SELECT COUNT(*)                                                         AS total_orders,
       SUM(has_items)                                                   AS orders_with_items,
       ROUND(SUM(item_value), 2)                                        AS gmv_all_statuses,
       ROUND(SUM(CASE WHEN is_delivered = 1 THEN item_value END), 2)    AS gmv_delivered,
       ROUND(SUM(CASE WHEN is_cancelled = 1 THEN item_value END), 2)    AS cancelled_order_value_exposure,
       ROUND(SUM(item_value) / NULLIF(SUM(has_items), 0), 2)            AS avg_order_value_excl_freight,
       ROUND(100 * SUM(is_cancelled) / COUNT(*), 2)                     AS cancel_rate_pct_of_all_orders,
       ROUND(100 * SUM(is_late) / COUNT(is_late), 2)                    AS late_rate_pct_of_delivered_with_date
FROM fact_orders;
