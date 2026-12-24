-- =====================================================================
-- 03b_Transform_Load_Staging.sql   (Phase 3, part 2: fill staging from raw)
-- Run AFTER 03_Create_Staging_Tables.sql. Safe to re-run (tables are emptied
-- first). Run the WHOLE script in one go. It uses a helper table tmp_geo
-- for geolocation and drops it at the end.
-- Transformations (all documented in the Decision Log):
--   * TRIM text; ids stay exactly as in the source
--   * text -> DATETIME / DATE / DECIMAL / INT
--   * state = UPPER, city = LOWER(TRIM); zip prefix padded to 5 digits
--   * data-quality problems are FLAGGED, never deleted or "fixed"
-- =====================================================================

USE marketplace_staging;

TRUNCATE TABLE dq_issue_log;
TRUNCATE TABLE etl_run_log;
TRUNCATE TABLE stg_orders;
TRUNCATE TABLE stg_order_items;
TRUNCATE TABLE stg_customers;
TRUNCATE TABLE stg_sellers;
TRUNCATE TABLE stg_category_translation;
TRUNCATE TABLE stg_products;
TRUNCATE TABLE stg_order_payments;
TRUNCATE TABLE stg_order_reviews;
TRUNCATE TABLE stg_geolocation;

-- ---------------------------------------------------------------------
-- 1. orders
-- ---------------------------------------------------------------------
INSERT INTO stg_orders
    (order_id, customer_id, order_status, purchased_at, approved_at,
     delivered_carrier_at, delivered_customer_at, estimated_delivery_date,
     flag_delivered_no_date, flag_nondelivered_has_date,
     flag_carrier_before_purchase, flag_customer_before_carrier, _src_row_id)
SELECT order_id, customer_id, order_status, purchased_at, approved_at,
       carrier_at, customer_at, est_date,
       COALESCE(order_status = 'delivered' AND customer_at IS NULL, 0),
       COALESCE(order_status <> 'delivered' AND customer_at IS NOT NULL, 0),
       COALESCE(carrier_at < purchased_at, 0),
       COALESCE(customer_at < carrier_at, 0),
       _src_row_id
FROM (
    SELECT TRIM(order_id)                 AS order_id,
           TRIM(customer_id)              AS customer_id,
           LOWER(TRIM(order_status))      AS order_status,
           STR_TO_DATE(order_purchase_timestamp,       '%Y-%m-%d %H:%i:%s') AS purchased_at,
           STR_TO_DATE(order_approved_at,              '%Y-%m-%d %H:%i:%s') AS approved_at,
           STR_TO_DATE(order_delivered_carrier_date,   '%Y-%m-%d %H:%i:%s') AS carrier_at,
           STR_TO_DATE(order_delivered_customer_date,  '%Y-%m-%d %H:%i:%s') AS customer_at,
           DATE(STR_TO_DATE(order_estimated_delivery_date, '%Y-%m-%d %H:%i:%s')) AS est_date,
           _src_row_id
    FROM marketplace_raw.raw_orders
) t;

-- ---------------------------------------------------------------------
-- 2. order items
-- ---------------------------------------------------------------------
INSERT INTO stg_order_items
    (order_id, order_item_id, product_id, seller_id, shipping_limit_at,
     price, freight_value, flag_zero_freight, _src_row_id)
SELECT TRIM(order_id),
       CAST(order_item_id AS UNSIGNED),
       TRIM(product_id),
       TRIM(seller_id),
       STR_TO_DATE(shipping_limit_date, '%Y-%m-%d %H:%i:%s'),
       CAST(price AS DECIMAL(10,2)),
       CAST(freight_value AS DECIMAL(10,2)),
       CAST(freight_value AS DECIMAL(10,2)) = 0,
       _src_row_id
FROM marketplace_raw.raw_order_items;

-- ---------------------------------------------------------------------
-- 3. customers / sellers
-- ---------------------------------------------------------------------
INSERT INTO stg_customers
    (customer_id, customer_unique_id, zip_code_prefix, city, state, _src_row_id)
SELECT TRIM(customer_id),
       TRIM(customer_unique_id),
       LPAD(TRIM(customer_zip_code_prefix), 5, '0'),
       LOWER(TRIM(customer_city)),
       UPPER(TRIM(customer_state)),
       _src_row_id
FROM marketplace_raw.raw_customers;

INSERT INTO stg_sellers
    (seller_id, zip_code_prefix, city, state, _src_row_id)
SELECT TRIM(seller_id),
       LPAD(TRIM(seller_zip_code_prefix), 5, '0'),
       LOWER(TRIM(seller_city)),
       UPPER(TRIM(seller_state)),
       _src_row_id
FROM marketplace_raw.raw_sellers;

-- ---------------------------------------------------------------------
-- 4. category translation (+ analyst-supplied labels for the 2 categories
--    missing from the source translation table, Decision D-015)
-- ---------------------------------------------------------------------
INSERT INTO stg_category_translation
    (product_category_name, product_category_name_english, is_manual_translation, _src_row_id)
SELECT TRIM(product_category_name), TRIM(product_category_name_english), 0, _src_row_id
FROM marketplace_raw.raw_category_translation;

INSERT IGNORE INTO stg_category_translation
    (product_category_name, product_category_name_english, is_manual_translation, _src_row_id)
VALUES
    ('pc_gamer', 'pc_gamer', 1, NULL),
    ('portateis_cozinha_e_preparadores_de_alimentos', 'portable_kitchen_and_food_preparers', 1, NULL);

-- ---------------------------------------------------------------------
-- 5. products
-- ---------------------------------------------------------------------
INSERT INTO stg_products
    (product_id, product_category_name, name_length, description_length,
     photos_qty, weight_g, length_cm, height_cm, width_cm, _src_row_id)
SELECT TRIM(product_id),
       NULLIF(TRIM(product_category_name), ''),
       CAST(product_name_lenght AS UNSIGNED),
       CAST(product_description_lenght AS UNSIGNED),
       CAST(product_photos_qty AS UNSIGNED),
       CAST(product_weight_g AS UNSIGNED),
       CAST(product_length_cm AS UNSIGNED),
       CAST(product_height_cm AS UNSIGNED),
       CAST(product_width_cm AS UNSIGNED),
       _src_row_id
FROM marketplace_raw.raw_products;

-- ---------------------------------------------------------------------
-- 6. payments
-- ---------------------------------------------------------------------
INSERT INTO stg_order_payments
    (order_id, payment_sequential, payment_type, payment_installments, payment_value,
     flag_nonpositive_value, flag_not_defined_type, flag_nonpositive_installments, _src_row_id)
SELECT TRIM(order_id),
       CAST(payment_sequential AS UNSIGNED),
       LOWER(TRIM(payment_type)),
       CAST(payment_installments AS UNSIGNED),
       CAST(payment_value AS DECIMAL(10,2)),
       CAST(payment_value AS DECIMAL(10,2)) <= 0,
       LOWER(TRIM(payment_type)) = 'not_defined',
       CAST(payment_installments AS UNSIGNED) = 0,
       _src_row_id
FROM marketplace_raw.raw_order_payments;

-- ---------------------------------------------------------------------
-- 7. reviews (all rows kept; latest per order gets review_rank_in_order = 1)
-- ---------------------------------------------------------------------
INSERT INTO stg_order_reviews
    (review_id, order_id, review_score, review_comment_title, review_comment_message,
     created_at, answered_at, review_rank_in_order, _src_row_id)
SELECT review_id, order_id, review_score, review_comment_title, review_comment_message,
       created_at, answered_at,
       ROW_NUMBER() OVER (PARTITION BY order_id
                          ORDER BY answered_at DESC, created_at DESC, review_id DESC),
       _src_row_id
FROM (
    SELECT TRIM(review_id) AS review_id,
           TRIM(order_id)  AS order_id,
           CAST(review_score AS UNSIGNED) AS review_score,
           review_comment_title,
           review_comment_message,
           STR_TO_DATE(review_creation_date,   '%Y-%m-%d %H:%i:%s') AS created_at,
           STR_TO_DATE(review_answer_timestamp,'%Y-%m-%d %H:%i:%s') AS answered_at,
           _src_row_id
    FROM marketplace_raw.raw_order_reviews
) t;

-- ---------------------------------------------------------------------
-- 8. geolocation -> one row per zip prefix
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS tmp_geo;
CREATE TABLE tmp_geo (   -- normal helper table (MySQL cannot reuse a TEMPORARY table several times in one query); dropped again at the end
    zip     CHAR(5),
    lat     DECIMAL(18,12),
    lng     DECIMAL(18,12),
    city    VARCHAR(100),
    state   CHAR(2),
    in_box  TINYINT,
    KEY ix_tmp_geo_zip (zip)
) ENGINE=InnoDB;

INSERT INTO tmp_geo (zip, lat, lng, city, state, in_box)
SELECT LPAD(TRIM(geolocation_zip_code_prefix), 5, '0'),
       CAST(geolocation_lat AS DECIMAL(18,12)),
       CAST(geolocation_lng AS DECIMAL(18,12)),
       LOWER(TRIM(geolocation_city)),
       UPPER(TRIM(geolocation_state)),
       CAST(geolocation_lat AS DECIMAL(18,12)) BETWEEN -34 AND 6
       AND CAST(geolocation_lng AS DECIMAL(18,12)) BETWEEN -74 AND -34
FROM marketplace_raw.raw_geolocation;

INSERT INTO stg_geolocation
    (zip_code_prefix, avg_lat, avg_lng, city, state,
     source_point_count, valid_point_count, states_in_source)
SELECT a.zip,
       a.avg_lat, a.avg_lng,
       c.city, s.state,
       a.n_points, a.n_valid, a.n_states
FROM (
    SELECT zip,
           ROUND(AVG(CASE WHEN in_box = 1 THEN lat END), 6) AS avg_lat,
           ROUND(AVG(CASE WHEN in_box = 1 THEN lng END), 6) AS avg_lng,
           COUNT(*)                                          AS n_points,
           SUM(in_box = 1)                                   AS n_valid,
           COUNT(DISTINCT state)                             AS n_states
    FROM tmp_geo
    GROUP BY zip
) a
JOIN (   -- most frequent state per prefix (ties: alphabetical)
    SELECT zip, state FROM (
        SELECT zip, state,
               ROW_NUMBER() OVER (PARTITION BY zip ORDER BY COUNT(*) DESC, state) AS rn
        FROM tmp_geo GROUP BY zip, state
    ) x WHERE rn = 1
) s ON s.zip = a.zip
JOIN (   -- most frequent city per prefix (ties: alphabetical)
    SELECT zip, city FROM (
        SELECT zip, city,
               ROW_NUMBER() OVER (PARTITION BY zip ORDER BY COUNT(*) DESC, city) AS rn
        FROM tmp_geo GROUP BY zip, city
    ) y WHERE rn = 1
) c ON c.zip = a.zip;

-- ---------------------------------------------------------------------
-- 9. DATA-QUALITY LOG (every number is computed from the data)
-- ---------------------------------------------------------------------
INSERT INTO dq_issue_log (table_name, check_name, rows_affected, treatment)
SELECT 'stg_orders', 'delivered_but_no_customer_delivery_date', SUM(flag_delivered_no_date),
       'Kept and flagged; is_late will be NULL; excluded from delivery metrics (D-012)' FROM stg_orders
UNION ALL SELECT 'stg_orders', 'not_delivered_but_has_customer_delivery_date', SUM(flag_nondelivered_has_date),
       'Kept and flagged; delivery metrics use status = delivered only (D-012)' FROM stg_orders
UNION ALL SELECT 'stg_orders', 'carrier_date_before_purchase', SUM(flag_carrier_before_purchase),
       'Kept and flagged, values not changed (D-013)' FROM stg_orders
UNION ALL SELECT 'stg_orders', 'customer_delivery_before_carrier_date', SUM(flag_customer_before_carrier),
       'Kept and flagged, values not changed (D-013)' FROM stg_orders
UNION ALL SELECT 'stg_orders', 'orders_without_any_item_rows', COUNT(*),
       'Kept; item-based value unavailable, payment value used for exposure (D-010)'
       FROM stg_orders o WHERE NOT EXISTS (SELECT 1 FROM stg_order_items i WHERE i.order_id = o.order_id)
UNION ALL SELECT 'stg_orders', 'orders_without_any_payment_row', COUNT(*),
       'Kept; payment value unavailable for these orders'
       FROM stg_orders o WHERE NOT EXISTS (SELECT 1 FROM stg_order_payments p WHERE p.order_id = o.order_id)
UNION ALL SELECT 'stg_orders', 'orders_without_any_review', COUNT(*),
       'Kept; excluded from review analysis'
       FROM stg_orders o WHERE NOT EXISTS (SELECT 1 FROM stg_order_reviews r WHERE r.order_id = o.order_id)
UNION ALL SELECT 'stg_order_items', 'items_with_zero_freight', SUM(flag_zero_freight),
       'Kept and flagged; freight ratio is 0 for these items' FROM stg_order_items
UNION ALL SELECT 'stg_order_payments', 'payment_rows_value_zero_or_negative', SUM(flag_nonpositive_value),
       'Kept and flagged (D-016)' FROM stg_order_payments
UNION ALL SELECT 'stg_order_payments', 'payment_rows_type_not_defined', SUM(flag_not_defined_type),
       'Kept and flagged (D-016)' FROM stg_order_payments
UNION ALL SELECT 'stg_order_payments', 'payment_rows_installments_zero', SUM(flag_nonpositive_installments),
       'Kept and flagged (D-016)' FROM stg_order_payments
UNION ALL SELECT 'stg_order_reviews', 'review_rows_with_repeated_review_id',
       SUM(c.n > 1) , 'Kept; key is (review_id, order_id) (D-009)'
       FROM (SELECT r.review_id, COUNT(*) OVER (PARTITION BY r.review_id) AS n FROM stg_order_reviews r) c
UNION ALL SELECT 'stg_order_reviews', 'non_latest_review_rows (rank > 1)', SUM(review_rank_in_order > 1),
       'Kept in staging/fact_reviews; excluded from order-level review score (D-009)' FROM stg_order_reviews
UNION ALL SELECT 'stg_products', 'products_with_null_category', SUM(product_category_name IS NULL),
       'Kept; labelled unknown in analytics (D-015)' FROM stg_products
UNION ALL SELECT 'stg_products', 'products_with_null_weight', SUM(weight_g IS NULL),
       'Kept as NULL' FROM stg_products
UNION ALL SELECT 'marketplace_raw.raw_products', 'products_whose_category_is_missing_from_source_translation', COUNT(*),
       'Analyst-supplied English labels added, flagged is_manual_translation = 1 (D-015)'
       FROM marketplace_raw.raw_products p
       WHERE NULLIF(TRIM(p.product_category_name), '') IS NOT NULL
         AND TRIM(p.product_category_name) NOT IN
             (SELECT TRIM(product_category_name) FROM marketplace_raw.raw_category_translation)
UNION ALL SELECT 'stg_customers', 'customer_rows_with_zip_prefix_not_in_geolocation', COUNT(*),
       'Kept; no map coordinates; state comes from customer table (D-014)'
       FROM stg_customers c WHERE NOT EXISTS (SELECT 1 FROM stg_geolocation g WHERE g.zip_code_prefix = c.zip_code_prefix)
UNION ALL SELECT 'stg_customers', 'people_(customer_unique_id)_seen_in_more_than_one_state', COUNT(*),
       'Kept; order-level location is used, not the person-level one (ER design note)'
       FROM (SELECT customer_unique_id FROM stg_customers GROUP BY customer_unique_id HAVING COUNT(DISTINCT state) > 1) m
UNION ALL SELECT 'stg_sellers', 'seller_rows_with_zip_prefix_not_in_geolocation', COUNT(*),
       'Kept; no map coordinates (D-014)'
       FROM stg_sellers s WHERE NOT EXISTS (SELECT 1 FROM stg_geolocation g WHERE g.zip_code_prefix = s.zip_code_prefix)
UNION ALL SELECT 'marketplace_raw.raw_geolocation', 'exact_duplicate_rows', COUNT(*) - (SELECT COUNT(*) FROM (SELECT DISTINCT geolocation_zip_code_prefix, geolocation_lat, geolocation_lng, geolocation_city, geolocation_state FROM marketplace_raw.raw_geolocation) d),
       'Collapsed by aggregating to one row per zip prefix (D-014)'
       FROM marketplace_raw.raw_geolocation
UNION ALL SELECT 'stg_geolocation', 'source_points_outside_brazil_box', SUM(source_point_count - valid_point_count),
       'Excluded from the average coordinate only (D-014)' FROM stg_geolocation
UNION ALL SELECT 'stg_geolocation', 'zip_prefixes_appearing_in_more_than_one_state', SUM(states_in_source > 1),
       'Most frequent state used (D-014)' FROM stg_geolocation;

-- ---------------------------------------------------------------------
-- 10. ETL row-count log (raw -> staging lineage)
-- ---------------------------------------------------------------------
INSERT INTO etl_run_log (source_table, source_rows, target_table, target_rows, note)
SELECT 'raw_orders', (SELECT COUNT(*) FROM marketplace_raw.raw_orders), 'stg_orders', (SELECT COUNT(*) FROM stg_orders), 'all rows kept'
UNION ALL SELECT 'raw_order_items', (SELECT COUNT(*) FROM marketplace_raw.raw_order_items), 'stg_order_items', (SELECT COUNT(*) FROM stg_order_items), 'all rows kept'
UNION ALL SELECT 'raw_customers', (SELECT COUNT(*) FROM marketplace_raw.raw_customers), 'stg_customers', (SELECT COUNT(*) FROM stg_customers), 'all rows kept'
UNION ALL SELECT 'raw_sellers', (SELECT COUNT(*) FROM marketplace_raw.raw_sellers), 'stg_sellers', (SELECT COUNT(*) FROM stg_sellers), 'all rows kept'
UNION ALL SELECT 'raw_products', (SELECT COUNT(*) FROM marketplace_raw.raw_products), 'stg_products', (SELECT COUNT(*) FROM stg_products), 'all rows kept'
UNION ALL SELECT 'raw_order_payments', (SELECT COUNT(*) FROM marketplace_raw.raw_order_payments), 'stg_order_payments', (SELECT COUNT(*) FROM stg_order_payments), 'all rows kept'
UNION ALL SELECT 'raw_order_reviews', (SELECT COUNT(*) FROM marketplace_raw.raw_order_reviews), 'stg_order_reviews', (SELECT COUNT(*) FROM stg_order_reviews), 'all rows kept'
UNION ALL SELECT 'raw_category_translation', (SELECT COUNT(*) FROM marketplace_raw.raw_category_translation), 'stg_category_translation', (SELECT COUNT(*) FROM stg_category_translation), '+ analyst-supplied rows (D-015)'
UNION ALL SELECT 'raw_geolocation', (SELECT COUNT(*) FROM marketplace_raw.raw_geolocation), 'stg_geolocation', (SELECT COUNT(*) FROM stg_geolocation), 'aggregated to one row per zip prefix';

DROP TABLE IF EXISTS tmp_geo;

SELECT * FROM etl_run_log;
SELECT table_name, check_name, rows_affected FROM dq_issue_log ORDER BY issue_id;
