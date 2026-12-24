-- =====================================================================
-- 02_Create_Raw_Tables.sql   (Phase 2)
-- One table per CSV. Rules for the raw layer:
--   * every source column is stored as text exactly as it appears
--     (no number/date conversion; that happens in staging)
--   * blank cells are stored as NULL (same rule used in Phase 1 profiling)
--   * NO primary/unique keys on business columns, so duplicate rows
--     (e.g. repeated review_id, geolocation duplicates) load untouched
--   * three extra columns give traceability:
--       _src_row_id   row number in the CSV (1 = first data row)
--       _source_file  which CSV the row came from
--       _loaded_at    when it was loaded
-- Re-running DROPs and recreates the raw tables (raw is reloaded from CSV).
-- =====================================================================

USE marketplace_raw;

DROP TABLE IF EXISTS raw_orders;
CREATE TABLE raw_orders (
    _src_row_id                    INT UNSIGNED NOT NULL,
    order_id                       VARCHAR(255),
    customer_id                    VARCHAR(255),
    order_status                   VARCHAR(255),
    order_purchase_timestamp       VARCHAR(255),
    order_approved_at              VARCHAR(255),
    order_delivered_carrier_date   VARCHAR(255),
    order_delivered_customer_date  VARCHAR(255),
    order_estimated_delivery_date  VARCHAR(255),
    _source_file                   VARCHAR(100) NOT NULL,
    _loaded_at                     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS raw_order_items;
CREATE TABLE raw_order_items (
    _src_row_id          INT UNSIGNED NOT NULL,
    order_id             VARCHAR(255),
    order_item_id        VARCHAR(255),
    product_id           VARCHAR(255),
    seller_id            VARCHAR(255),
    shipping_limit_date  VARCHAR(255),
    price                VARCHAR(255),
    freight_value        VARCHAR(255),
    _source_file         VARCHAR(100) NOT NULL,
    _loaded_at           DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS raw_customers;
CREATE TABLE raw_customers (
    _src_row_id               INT UNSIGNED NOT NULL,
    customer_id               VARCHAR(255),
    customer_unique_id        VARCHAR(255),
    customer_zip_code_prefix  VARCHAR(255),
    customer_city             VARCHAR(255),
    customer_state            VARCHAR(255),
    _source_file              VARCHAR(100) NOT NULL,
    _loaded_at                DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS raw_sellers;
CREATE TABLE raw_sellers (
    _src_row_id             INT UNSIGNED NOT NULL,
    seller_id               VARCHAR(255),
    seller_zip_code_prefix  VARCHAR(255),
    seller_city             VARCHAR(255),
    seller_state            VARCHAR(255),
    _source_file            VARCHAR(100) NOT NULL,
    _loaded_at              DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- NB: the source file really spells "lenght" in two column names.
DROP TABLE IF EXISTS raw_products;
CREATE TABLE raw_products (
    _src_row_id                 INT UNSIGNED NOT NULL,
    product_id                  VARCHAR(255),
    product_category_name        VARCHAR(255),
    product_name_lenght          VARCHAR(255),
    product_description_lenght   VARCHAR(255),
    product_photos_qty           VARCHAR(255),
    product_weight_g             VARCHAR(255),
    product_length_cm            VARCHAR(255),
    product_height_cm            VARCHAR(255),
    product_width_cm             VARCHAR(255),
    _source_file                 VARCHAR(100) NOT NULL,
    _loaded_at                   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS raw_order_payments;
CREATE TABLE raw_order_payments (
    _src_row_id           INT UNSIGNED NOT NULL,
    order_id              VARCHAR(255),
    payment_sequential    VARCHAR(255),
    payment_type          VARCHAR(255),
    payment_installments  VARCHAR(255),
    payment_value         VARCHAR(255),
    _source_file          VARCHAR(100) NOT NULL,
    _loaded_at            DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS raw_order_reviews;
CREATE TABLE raw_order_reviews (
    _src_row_id              INT UNSIGNED NOT NULL,
    review_id                VARCHAR(255),
    order_id                 VARCHAR(255),
    review_score             VARCHAR(255),
    review_comment_title     TEXT,
    review_comment_message   TEXT,
    review_creation_date     VARCHAR(255),
    review_answer_timestamp  VARCHAR(255),
    _source_file             VARCHAR(100) NOT NULL,
    _loaded_at               DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS raw_geolocation;
CREATE TABLE raw_geolocation (
    _src_row_id                  INT UNSIGNED NOT NULL,
    geolocation_zip_code_prefix  VARCHAR(255),
    geolocation_lat              VARCHAR(255),
    geolocation_lng              VARCHAR(255),
    geolocation_city             VARCHAR(255),
    geolocation_state            VARCHAR(255),
    _source_file                 VARCHAR(100) NOT NULL,
    _loaded_at                   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

DROP TABLE IF EXISTS raw_category_translation;
CREATE TABLE raw_category_translation (
    _src_row_id                    INT UNSIGNED NOT NULL,
    product_category_name          VARCHAR(255),
    product_category_name_english  VARCHAR(255),
    _source_file                   VARCHAR(100) NOT NULL,
    _loaded_at                     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (_src_row_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

SHOW TABLES;
