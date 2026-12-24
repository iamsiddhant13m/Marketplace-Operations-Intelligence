-- =====================================================================
-- 05_Create_Indexes.sql   (Phase 4, part 3)
-- Primary keys, unique keys and foreign keys already exist (04). Their
-- columns are indexed automatically. These extra indexes speed up the
-- filters / GROUP BYs used by the analysis queries and Power BI.
-- Run ONCE after 04b. If you re-run 04_Create_Analytics_Tables.sql (which
-- drops the tables and their indexes), run this script again afterwards.
-- (Running it twice in a row gives "Duplicate key name": harmless.)
-- =====================================================================

USE marketplace_analytics;

-- fact_orders: status / geography / delivery performance / time
CREATE INDEX ix_fo_status       ON fact_orders (order_status);
CREATE INDEX ix_fo_state        ON fact_orders (customer_state);
CREATE INDEX ix_fo_late         ON fact_orders (is_late, customer_state);
CREATE INDEX ix_fo_purchased    ON fact_orders (purchased_at);
CREATE INDEX ix_fo_delivered    ON fact_orders (delivered_customer_at);

-- fact_order_items: (order_id, order_item_id) is the PK; product/seller FKs are indexed
CREATE INDEX ix_foi_seller_order ON fact_order_items (seller_key, order_id);

-- fact_payments / fact_reviews
CREATE INDEX ix_fp_type          ON fact_payments (payment_type);
CREATE INDEX ix_fr_latest_score  ON fact_reviews (is_latest_for_order, review_score);

-- dimensions
CREATE INDEX ix_dc_state         ON dim_customer (state);
CREATE INDEX ix_ds_state         ON dim_seller (state);
CREATE INDEX ix_dp_category_en   ON dim_product (category_en);
CREATE INDEX ix_dg_state         ON dim_geography (state, macro_region);

-- list the indexes that now exist
SELECT table_name, index_name, GROUP_CONCAT(column_name ORDER BY seq_in_index) AS columns_indexed
FROM information_schema.statistics
WHERE table_schema = 'marketplace_analytics'
GROUP BY table_name, index_name
ORDER BY table_name, index_name;
