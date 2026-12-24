-- =====================================================================
-- 04b_Load_Analytics.sql   (Phase 4, part 2: fill the star schema)
-- Run AFTER 04_Create_Analytics_Tables.sql. Safe to re-run (tables emptied
-- first). Run the WHOLE script in one go. Source = marketplace_staging only.
-- Order matters: dimensions first, then facts (foreign keys).
-- =====================================================================

USE marketplace_analytics;

SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE fact_reviews;
TRUNCATE TABLE fact_payments;
TRUNCATE TABLE fact_order_items;
TRUNCATE TABLE fact_orders;
TRUNCATE TABLE dim_product;
TRUNCATE TABLE dim_seller;
TRUNCATE TABLE dim_customer;
TRUNCATE TABLE dim_geography;
TRUNCATE TABLE dim_date;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- 1. dim_date (helper table of digits builds 1,096 days without recursion)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS tmp_digits;
CREATE TABLE tmp_digits (n TINYINT NOT NULL PRIMARY KEY);
INSERT INTO tmp_digits (n) VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9);

INSERT INTO dim_date
    (date_key, full_date, year_num, quarter_num, month_num, month_name, month_label,
     day_of_month, day_of_week, day_name, iso_week, is_weekend)
SELECT CAST(DATE_FORMAT(d, '%Y%m%d') AS UNSIGNED),
       d, YEAR(d), QUARTER(d), MONTH(d), MONTHNAME(d), DATE_FORMAT(d, '%Y-%m'),
       DAYOFMONTH(d), WEEKDAY(d) + 1, DAYNAME(d), WEEK(d, 3),
       WEEKDAY(d) >= 5
FROM (
    SELECT DATE_ADD('2016-01-01', INTERVAL (a.n + 10 * b.n + 100 * c.n + 1000 * e.n) DAY) AS d
    FROM tmp_digits a, tmp_digits b, tmp_digits c, tmp_digits e
) t
WHERE d <= '2018-12-31';

DROP TABLE IF EXISTS tmp_digits;

-- ---------------------------------------------------------------------
-- 2. dim_geography
--    (a) every zip prefix from the geolocation file
--    (b) prefixes used by customers / sellers but missing from geolocation:
--        no coordinates, city/state = most frequent value in customer/seller data
--    macro_region: IBGE grouping of the 27 states (derived, D-006)
-- ---------------------------------------------------------------------
INSERT INTO dim_geography
    (zip_code_prefix, avg_lat, avg_lng, city, state, macro_region, has_coordinates, source_point_count)
SELECT g.zip_code_prefix, g.avg_lat, g.avg_lng, g.city, g.state,
       CASE WHEN g.state IN ('AC','AP','AM','PA','RO','RR','TO')                 THEN 'North'
            WHEN g.state IN ('AL','BA','CE','MA','PB','PE','PI','RN','SE')       THEN 'Northeast'
            WHEN g.state IN ('DF','GO','MT','MS')                                THEN 'Central-West'
            WHEN g.state IN ('ES','MG','RJ','SP')                                THEN 'Southeast'
            WHEN g.state IN ('PR','RS','SC')                                     THEN 'South'
            ELSE 'Unknown' END,
       g.avg_lat IS NOT NULL,
       g.source_point_count
FROM marketplace_staging.stg_geolocation g;

INSERT INTO dim_geography
    (zip_code_prefix, avg_lat, avg_lng, city, state, macro_region, has_coordinates, source_point_count)
SELECT m.zip, NULL, NULL, m.city, m.state,
       CASE WHEN m.state IN ('AC','AP','AM','PA','RO','RR','TO')                 THEN 'North'
            WHEN m.state IN ('AL','BA','CE','MA','PB','PE','PI','RN','SE')       THEN 'Northeast'
            WHEN m.state IN ('DF','GO','MT','MS')                                THEN 'Central-West'
            WHEN m.state IN ('ES','MG','RJ','SP')                                THEN 'Southeast'
            WHEN m.state IN ('PR','RS','SC')                                     THEN 'South'
            ELSE 'Unknown' END,
       0, 0
FROM (
    SELECT zip, city, state
    FROM (
        SELECT zip, city, state,
               ROW_NUMBER() OVER (PARTITION BY zip ORDER BY cnt DESC, state, city) AS rn
        FROM (
            SELECT u.zip, u.city, u.state, COUNT(*) AS cnt
            FROM (
                SELECT zip_code_prefix AS zip, city, state FROM marketplace_staging.stg_customers
                UNION ALL
                SELECT zip_code_prefix AS zip, city, state FROM marketplace_staging.stg_sellers
            ) u
            WHERE u.zip IS NOT NULL
              AND NOT EXISTS (SELECT 1 FROM marketplace_staging.stg_geolocation g
                              WHERE g.zip_code_prefix = u.zip)
            GROUP BY u.zip, u.city, u.state
        ) x
    ) y
    WHERE rn = 1
) m;

-- ---------------------------------------------------------------------
-- 3. dim_customer: one row per person (customer_unique_id)
-- ---------------------------------------------------------------------
INSERT INTO dim_customer
    (customer_unique_id, zip_code_prefix, city, state, states_seen, customer_id_count)
SELECT r.customer_unique_id, r.zip_code_prefix, r.city, r.state, a.states_seen, a.customer_id_count
FROM (
    SELECT c.customer_unique_id, c.zip_code_prefix, c.city, c.state,
           ROW_NUMBER() OVER (PARTITION BY c.customer_unique_id
                              ORDER BY o.purchased_at DESC, c.customer_id DESC) AS rn
    FROM marketplace_staging.stg_customers c
    LEFT JOIN marketplace_staging.stg_orders o ON o.customer_id = c.customer_id
) r
JOIN (
    SELECT customer_unique_id,
           COUNT(DISTINCT state) AS states_seen,
           COUNT(*)              AS customer_id_count
    FROM marketplace_staging.stg_customers
    GROUP BY customer_unique_id
) a ON a.customer_unique_id = r.customer_unique_id
WHERE r.rn = 1;

-- ---------------------------------------------------------------------
-- 4. dim_seller, dim_product
-- ---------------------------------------------------------------------
INSERT INTO dim_seller (seller_id, zip_code_prefix, city, state)
SELECT seller_id, zip_code_prefix, city, state
FROM marketplace_staging.stg_sellers;

INSERT INTO dim_product
    (product_id, category_pt, category_en, is_manual_translation, weight_g, length_cm,
     height_cm, width_cm, volume_cm3, photos_qty, name_length, description_length)
SELECT p.product_id,
       COALESCE(p.product_category_name, 'unknown'),
       CASE WHEN p.product_category_name IS NULL THEN 'unknown'
            ELSE COALESCE(t.product_category_name_english, p.product_category_name) END,
       COALESCE(t.is_manual_translation, 0),
       p.weight_g, p.length_cm, p.height_cm, p.width_cm,
       p.length_cm * p.height_cm * p.width_cm,
       p.photos_qty, p.name_length, p.description_length
FROM marketplace_staging.stg_products p
LEFT JOIN marketplace_staging.stg_category_translation t
       ON t.product_category_name = p.product_category_name;

-- ---------------------------------------------------------------------
-- 5. fact_orders: ONE ROW PER ORDER.
--    Items, payments and reviews are each summed to one row per order
--    BEFORE they are joined (aggregate first, then join = no fan-out).
-- ---------------------------------------------------------------------
INSERT INTO fact_orders
    (order_id, customer_id, customer_key, customer_zip, customer_state, purchase_date_key,
     order_status, purchased_at, approved_at, delivered_carrier_at, delivered_customer_at,
     estimated_delivery_date, delivery_days, delay_days,
     is_delivered, is_cancelled, is_unavailable, is_late,
     has_items, item_count, seller_count, item_value, freight_value, order_value_incl_freight,
     payment_count, payment_value_total, review_count, review_score_latest, has_review,
     flag_delivery_date_anomaly)
SELECT o.order_id, o.customer_id, dc.customer_key, c.zip_code_prefix, c.state,
       CAST(DATE_FORMAT(o.purchased_at, '%Y%m%d') AS UNSIGNED),
       o.order_status, o.purchased_at, o.approved_at, o.delivered_carrier_at, o.delivered_customer_at,
       o.estimated_delivery_date,
       CASE WHEN o.order_status = 'delivered' AND o.delivered_customer_at IS NOT NULL
            THEN DATEDIFF(DATE(o.delivered_customer_at), DATE(o.purchased_at)) END,
       CASE WHEN o.order_status = 'delivered' AND o.delivered_customer_at IS NOT NULL
            THEN DATEDIFF(DATE(o.delivered_customer_at), o.estimated_delivery_date) END,
       o.order_status = 'delivered',
       o.order_status = 'canceled',
       o.order_status = 'unavailable',
       CASE WHEN o.order_status = 'delivered' AND o.delivered_customer_at IS NOT NULL
            THEN DATEDIFF(DATE(o.delivered_customer_at), o.estimated_delivery_date) > 0 END,
       COALESCE(i.item_count, 0) > 0,
       COALESCE(i.item_count, 0),
       COALESCE(i.seller_count, 0),
       i.item_value,
       i.freight_value,
       i.item_value + i.freight_value,
       COALESCE(p.payment_count, 0),
       p.payment_value_total,
       COALESCE(r.review_count, 0),
       r.review_score_latest,
       COALESCE(r.review_count, 0) > 0,
       o.flag_carrier_before_purchase OR o.flag_customer_before_carrier
FROM marketplace_staging.stg_orders o
JOIN marketplace_staging.stg_customers c ON c.customer_id = o.customer_id
JOIN dim_customer dc ON dc.customer_unique_id = c.customer_unique_id
LEFT JOIN (
    SELECT order_id, COUNT(*) AS item_count, COUNT(DISTINCT seller_id) AS seller_count,
           SUM(price) AS item_value, SUM(freight_value) AS freight_value
    FROM marketplace_staging.stg_order_items GROUP BY order_id
) i ON i.order_id = o.order_id
LEFT JOIN (
    SELECT order_id, COUNT(*) AS payment_count, SUM(payment_value) AS payment_value_total
    FROM marketplace_staging.stg_order_payments GROUP BY order_id
) p ON p.order_id = o.order_id
LEFT JOIN (
    SELECT order_id, COUNT(*) AS review_count,
           MAX(CASE WHEN review_rank_in_order = 1 THEN review_score END) AS review_score_latest
    FROM marketplace_staging.stg_order_reviews GROUP BY order_id
) r ON r.order_id = o.order_id;

-- ---------------------------------------------------------------------
-- 6. other facts
-- ---------------------------------------------------------------------
INSERT INTO fact_order_items
    (order_id, order_item_id, product_key, seller_key, shipping_limit_at, price, freight_value)
SELECT i.order_id, i.order_item_id, dp.product_key, ds.seller_key,
       i.shipping_limit_at, i.price, i.freight_value
FROM marketplace_staging.stg_order_items i
JOIN dim_product dp ON dp.product_id = i.product_id
JOIN dim_seller  ds ON ds.seller_id  = i.seller_id;

INSERT INTO fact_payments
    (order_id, payment_sequential, payment_type, payment_installments, payment_value,
     flag_nonpositive_value)
SELECT order_id, payment_sequential, payment_type, payment_installments, payment_value,
       flag_nonpositive_value
FROM marketplace_staging.stg_order_payments;

INSERT INTO fact_reviews
    (review_id, order_id, review_score, has_comment, created_at, answered_at, is_latest_for_order)
SELECT review_id, order_id, review_score,
       review_comment_message IS NOT NULL AND TRIM(review_comment_message) <> '',
       created_at, answered_at,
       review_rank_in_order = 1
FROM marketplace_staging.stg_order_reviews;

-- quick look
SELECT 'dim_date' AS table_name, COUNT(*) AS rows_loaded FROM dim_date
UNION ALL SELECT 'dim_geography', COUNT(*) FROM dim_geography
UNION ALL SELECT 'dim_customer', COUNT(*) FROM dim_customer
UNION ALL SELECT 'dim_seller', COUNT(*) FROM dim_seller
UNION ALL SELECT 'dim_product', COUNT(*) FROM dim_product
UNION ALL SELECT 'fact_orders', COUNT(*) FROM fact_orders
UNION ALL SELECT 'fact_order_items', COUNT(*) FROM fact_order_items
UNION ALL SELECT 'fact_payments', COUNT(*) FROM fact_payments
UNION ALL SELECT 'fact_reviews', COUNT(*) FROM fact_reviews;
