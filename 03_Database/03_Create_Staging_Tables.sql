-- =====================================================================
-- 03_Create_Staging_Tables.sql   (Phase 3, part 1: table structures)
-- Staging = cleaned, correctly typed copy of raw. Rules:
--   * proper data types (DATETIME, DECIMAL, INT) instead of text
--   * snake_case names; the source typo "lenght" becomes "length"
--   * primary keys on the real business keys (a duplicate would fail the
--     load loudly instead of slipping through)
--   * *_flag columns mark known data-quality issues; NO rows are deleted
--     and no source values are corrected (see Decision_Log D-012, D-013)
--   * _src_row_id links every row back to marketplace_raw
-- Foreign keys are checked with queries (06_Data_Validation.sql Part 2)
-- and enforced for real in the analytics layer (Phase 4).
-- Re-running DROPs and recreates the staging tables (nothing in raw changes).
-- =====================================================================

USE marketplace_staging;

-- ---------- logs ----------
DROP TABLE IF EXISTS dq_issue_log;
CREATE TABLE dq_issue_log (
    issue_id       INT UNSIGNED NOT NULL AUTO_INCREMENT,
    table_name     VARCHAR(60)  NOT NULL,
    check_name     VARCHAR(120) NOT NULL,
    rows_affected  INT          NOT NULL,
    treatment      VARCHAR(255) NOT NULL,
    logged_at      DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (issue_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS etl_run_log;
CREATE TABLE etl_run_log (
    log_id        INT UNSIGNED NOT NULL AUTO_INCREMENT,
    source_table  VARCHAR(60)  NOT NULL,
    source_rows   INT          NOT NULL,
    target_table  VARCHAR(60)  NOT NULL,
    target_rows   INT          NOT NULL,
    note          VARCHAR(255) NULL,
    logged_at     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (log_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- orders ----------
DROP TABLE IF EXISTS stg_orders;
CREATE TABLE stg_orders (
    order_id                      CHAR(32)     NOT NULL,
    customer_id                   CHAR(32)     NOT NULL,
    order_status                  VARCHAR(20)  NOT NULL,
    purchased_at                  DATETIME     NULL,
    approved_at                   DATETIME     NULL,
    delivered_carrier_at          DATETIME     NULL,
    delivered_customer_at         DATETIME     NULL,
    estimated_delivery_date       DATE         NULL,   -- all source values are midnight (Phase 1)
    flag_delivered_no_date        TINYINT      NOT NULL DEFAULT 0,  -- status delivered but no customer date
    flag_nondelivered_has_date    TINYINT      NOT NULL DEFAULT 0,  -- not delivered but has customer date
    flag_carrier_before_purchase  TINYINT      NOT NULL DEFAULT 0,
    flag_customer_before_carrier  TINYINT      NOT NULL DEFAULT 0,
    _src_row_id                   INT UNSIGNED NOT NULL,
    PRIMARY KEY (order_id),
    UNIQUE KEY uq_stg_orders_src (_src_row_id),
    KEY ix_stg_orders_customer (customer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- order items ----------
DROP TABLE IF EXISTS stg_order_items;
CREATE TABLE stg_order_items (
    order_id          CHAR(32)       NOT NULL,
    order_item_id     SMALLINT UNSIGNED NOT NULL,
    product_id        CHAR(32)       NOT NULL,
    seller_id         CHAR(32)       NOT NULL,
    shipping_limit_at DATETIME       NULL,
    price             DECIMAL(10,2)  NOT NULL,
    freight_value     DECIMAL(10,2)  NOT NULL,
    flag_zero_freight TINYINT        NOT NULL DEFAULT 0,
    _src_row_id       INT UNSIGNED   NOT NULL,
    PRIMARY KEY (order_id, order_item_id),
    UNIQUE KEY uq_stg_items_src (_src_row_id),
    KEY ix_stg_items_product (product_id),
    KEY ix_stg_items_seller (seller_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- customers ----------
DROP TABLE IF EXISTS stg_customers;
CREATE TABLE stg_customers (
    customer_id         CHAR(32)     NOT NULL,   -- one per ORDER
    customer_unique_id  CHAR(32)     NOT NULL,   -- one per PERSON
    zip_code_prefix     CHAR(5)      NULL,
    city                VARCHAR(100) NULL,
    state               CHAR(2)      NULL,
    _src_row_id         INT UNSIGNED NOT NULL,
    PRIMARY KEY (customer_id),
    UNIQUE KEY uq_stg_customers_src (_src_row_id),
    KEY ix_stg_customers_unique (customer_unique_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- sellers ----------
DROP TABLE IF EXISTS stg_sellers;
CREATE TABLE stg_sellers (
    seller_id        CHAR(32)     NOT NULL,
    zip_code_prefix  CHAR(5)      NULL,
    city             VARCHAR(100) NULL,
    state            CHAR(2)      NULL,
    _src_row_id      INT UNSIGNED NOT NULL,
    PRIMARY KEY (seller_id),
    UNIQUE KEY uq_stg_sellers_src (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- category translation ----------
DROP TABLE IF EXISTS stg_category_translation;
CREATE TABLE stg_category_translation (
    product_category_name          VARCHAR(100) NOT NULL,
    product_category_name_english  VARCHAR(100) NOT NULL,
    is_manual_translation          TINYINT      NOT NULL DEFAULT 0,  -- 1 = added by analyst (D-015)
    _src_row_id                    INT UNSIGNED NULL,
    PRIMARY KEY (product_category_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- products ----------
DROP TABLE IF EXISTS stg_products;
CREATE TABLE stg_products (
    product_id              CHAR(32)     NOT NULL,
    product_category_name   VARCHAR(100) NULL,       -- NULL kept as NULL here; 'unknown' label is applied in analytics
    name_length             INT          NULL,       -- source column: product_name_lenght
    description_length      INT          NULL,       -- source column: product_description_lenght
    photos_qty              INT          NULL,
    weight_g                INT          NULL,
    length_cm               INT          NULL,
    height_cm               INT          NULL,
    width_cm                INT          NULL,
    _src_row_id             INT UNSIGNED NOT NULL,
    PRIMARY KEY (product_id),
    UNIQUE KEY uq_stg_products_src (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- payments ----------
DROP TABLE IF EXISTS stg_order_payments;
CREATE TABLE stg_order_payments (
    order_id                     CHAR(32)       NOT NULL,
    payment_sequential           SMALLINT UNSIGNED NOT NULL,
    payment_type                 VARCHAR(20)    NOT NULL,
    payment_installments         SMALLINT UNSIGNED NOT NULL,
    payment_value                DECIMAL(10,2)  NOT NULL,
    flag_nonpositive_value       TINYINT        NOT NULL DEFAULT 0,
    flag_not_defined_type        TINYINT        NOT NULL DEFAULT 0,
    flag_nonpositive_installments TINYINT       NOT NULL DEFAULT 0,
    _src_row_id                  INT UNSIGNED   NOT NULL,
    PRIMARY KEY (order_id, payment_sequential),
    UNIQUE KEY uq_stg_payments_src (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- reviews ----------
-- review_id alone is NOT unique in the source (D-009), so the key is
-- (review_id, order_id). review_rank_in_order = 1 marks the LATEST review
-- of each order (newest answer time, then creation time, then review_id).
DROP TABLE IF EXISTS stg_order_reviews;
CREATE TABLE stg_order_reviews (
    review_id             CHAR(32)     NOT NULL,
    order_id              CHAR(32)     NOT NULL,
    review_score          TINYINT      NOT NULL,
    review_comment_title  TEXT         NULL,
    review_comment_message TEXT        NULL,
    created_at            DATETIME     NULL,
    answered_at           DATETIME     NULL,
    review_rank_in_order  SMALLINT     NOT NULL,
    _src_row_id           INT UNSIGNED NOT NULL,
    PRIMARY KEY (review_id, order_id),
    UNIQUE KEY uq_stg_reviews_src (_src_row_id),
    KEY ix_stg_reviews_order (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- geolocation (one row per zip prefix) ----------
-- Source has ~1M rows with many points per prefix. Here: one row per prefix,
-- average of the valid points only (inside a rough Brazil box, D-014),
-- most frequent city/state. Used for map placement only.
DROP TABLE IF EXISTS stg_geolocation;
CREATE TABLE stg_geolocation (
    zip_code_prefix     CHAR(5)       NOT NULL,
    avg_lat             DECIMAL(9,6)  NULL,
    avg_lng             DECIMAL(9,6)  NULL,
    city                VARCHAR(100)  NULL,
    state               CHAR(2)       NULL,
    source_point_count  INT UNSIGNED  NOT NULL,
    valid_point_count   INT UNSIGNED  NOT NULL,
    states_in_source    TINYINT UNSIGNED NOT NULL,
    PRIMARY KEY (zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

SHOW TABLES;
