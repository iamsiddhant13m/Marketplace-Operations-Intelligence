-- =====================================================================
-- 04_Create_Analytics_Tables.sql   (Phase 4, part 1: table structures)
-- The star schema in marketplace_analytics.
--
--   DIMENSIONS (descriptions)            FACTS (measurements)
--   dim_date       one row per day       fact_orders       ONE ROW PER ORDER
--   dim_geography  one row per zip       fact_order_items  one row per item in an order
--   dim_customer   one row per PERSON    fact_payments     one row per payment record
--   dim_seller     one row per seller    fact_reviews      one row per review
--   dim_product    one row per product
--
-- GRAIN RULE (prevents double counting): never join fact_order_items,
-- fact_payments and fact_reviews to EACH OTHER. Each is joined to
-- fact_orders on order_id; fact_orders already carries the rolled-up
-- item / payment / review numbers for order-level KPIs.
--
-- Real PRIMARY KEYS and FOREIGN KEYS are enforced here. Re-running DROPs
-- and recreates these tables (staging and raw are not touched).
-- Column names avoid MySQL reserved words (e.g. YEAR_MONTH).
-- =====================================================================

USE marketplace_analytics;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS fact_reviews;
DROP TABLE IF EXISTS fact_payments;
DROP TABLE IF EXISTS fact_order_items;
DROP TABLE IF EXISTS fact_orders;
DROP TABLE IF EXISTS dim_product;
DROP TABLE IF EXISTS dim_seller;
DROP TABLE IF EXISTS dim_customer;
DROP TABLE IF EXISTS dim_geography;
DROP TABLE IF EXISTS dim_date;
SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- dim_date: one row per calendar day, 2016-01-01 to 2018-12-31
-- ---------------------------------------------------------------------
CREATE TABLE dim_date (
    date_key       INT UNSIGNED NOT NULL,          -- 20170131 style
    full_date      DATE         NOT NULL,
    year_num       SMALLINT     NOT NULL,
    quarter_num    TINYINT      NOT NULL,
    month_num      TINYINT      NOT NULL,
    month_name     VARCHAR(10)  NOT NULL,
    month_label    CHAR(7)      NOT NULL,          -- 2017-01 (sorts correctly)
    day_of_month   TINYINT      NOT NULL,
    day_of_week    TINYINT      NOT NULL,          -- 1 = Monday ... 7 = Sunday
    day_name       VARCHAR(10)  NOT NULL,
    iso_week       TINYINT      NOT NULL,
    is_weekend     TINYINT      NOT NULL,
    PRIMARY KEY (date_key),
    UNIQUE KEY uq_dim_date_full (full_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- dim_geography: one row per zip prefix. Prefixes that exist in customer /
-- seller data but not in the geolocation file are included with
-- has_coordinates = 0 (no map point), so real foreign keys are possible.
-- macro_region is a DERIVED grouping of states (IBGE regions), D-006.
-- ---------------------------------------------------------------------
CREATE TABLE dim_geography (
    zip_code_prefix     CHAR(5)       NOT NULL,
    avg_lat             DECIMAL(9,6)  NULL,
    avg_lng             DECIMAL(9,6)  NULL,
    city                VARCHAR(100)  NULL,
    state               CHAR(2)       NULL,
    macro_region        VARCHAR(20)   NOT NULL,
    has_coordinates     TINYINT       NOT NULL,
    source_point_count  INT UNSIGNED  NOT NULL,
    PRIMARY KEY (zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- dim_customer: one row per PERSON (customer_unique_id).
-- Location = the person's most recent order. 39 people appear in more than
-- one state, so order-level location lives on fact_orders, not here.
-- ---------------------------------------------------------------------
CREATE TABLE dim_customer (
    customer_key        INT UNSIGNED NOT NULL AUTO_INCREMENT,
    customer_unique_id  CHAR(32)     NOT NULL,
    zip_code_prefix     CHAR(5)      NULL,
    city                VARCHAR(100) NULL,
    state               CHAR(2)      NULL,
    states_seen         TINYINT UNSIGNED NOT NULL,   -- how many different states this person used
    customer_id_count   SMALLINT UNSIGNED NOT NULL,  -- customer_id values (= orders) for this person
    PRIMARY KEY (customer_key),
    UNIQUE KEY uq_dim_customer_unique (customer_unique_id),
    CONSTRAINT fk_dim_customer_geo FOREIGN KEY (zip_code_prefix)
        REFERENCES dim_geography (zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE dim_seller (
    seller_key       INT UNSIGNED NOT NULL AUTO_INCREMENT,
    seller_id        CHAR(32)     NOT NULL,
    zip_code_prefix  CHAR(5)      NULL,
    city             VARCHAR(100) NULL,
    state            CHAR(2)      NULL,
    PRIMARY KEY (seller_key),
    UNIQUE KEY uq_dim_seller_id (seller_id),
    CONSTRAINT fk_dim_seller_geo FOREIGN KEY (zip_code_prefix)
        REFERENCES dim_geography (zip_code_prefix)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- category_en: English name; 'unknown' when the product has no category (D-015)
CREATE TABLE dim_product (
    product_key           INT UNSIGNED NOT NULL AUTO_INCREMENT,
    product_id            CHAR(32)     NOT NULL,
    category_pt           VARCHAR(100) NOT NULL,
    category_en           VARCHAR(100) NOT NULL,
    is_manual_translation TINYINT      NOT NULL,
    weight_g              INT          NULL,
    length_cm             INT          NULL,
    height_cm             INT          NULL,
    width_cm              INT          NULL,
    volume_cm3            BIGINT       NULL,        -- derived: length x height x width
    photos_qty            INT          NULL,
    name_length           INT          NULL,
    description_length    INT          NULL,
    PRIMARY KEY (product_key),
    UNIQUE KEY uq_dim_product_id (product_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- fact_orders: ONE ROW PER ORDER. Use this table for every order-level KPI.
--   is_late is only defined for delivered orders that have a customer
--   delivery date (otherwise NULL, never 0)  -> D-003, D-012.
--   delay_days > 0 means late (compared at DATE level).
--   item_value / freight_value / payment_value_total are NULL when the
--   order has no item / payment rows (unknown, not zero)  -> D-010.
-- ---------------------------------------------------------------------
CREATE TABLE fact_orders (
    order_id                   CHAR(32)      NOT NULL,
    customer_id                CHAR(32)      NOT NULL,   -- degenerate key (per-order id)
    customer_key               INT UNSIGNED  NOT NULL,
    customer_zip               CHAR(5)       NULL,       -- ship-to area of THIS order
    customer_state             CHAR(2)       NULL,
    purchase_date_key          INT UNSIGNED  NULL,
    order_status               VARCHAR(20)   NOT NULL,
    purchased_at               DATETIME      NULL,
    approved_at                DATETIME      NULL,
    delivered_carrier_at       DATETIME      NULL,
    delivered_customer_at      DATETIME      NULL,
    estimated_delivery_date    DATE          NULL,
    delivery_days              INT           NULL,       -- calendar days purchase -> delivery
    delay_days                 INT           NULL,       -- delivery date minus estimated date
    is_delivered               TINYINT       NOT NULL,
    is_cancelled               TINYINT       NOT NULL,
    is_unavailable             TINYINT       NOT NULL,
    is_late                    TINYINT       NULL,
    has_items                  TINYINT       NOT NULL,
    item_count                 SMALLINT UNSIGNED NOT NULL,
    seller_count               SMALLINT UNSIGNED NOT NULL,
    item_value                 DECIMAL(12,2) NULL,       -- sum of price (GMV basis, D-001)
    freight_value              DECIMAL(12,2) NULL,       -- freight CHARGED, not logistics cost
    order_value_incl_freight   DECIMAL(12,2) NULL,
    payment_count              SMALLINT UNSIGNED NOT NULL,
    payment_value_total        DECIMAL(12,2) NULL,
    review_count               SMALLINT UNSIGNED NOT NULL,
    review_score_latest        TINYINT       NULL,       -- latest review only (D-009)
    has_review                 TINYINT       NOT NULL,
    flag_delivery_date_anomaly TINYINT       NOT NULL,   -- carrier/customer date out of order
    PRIMARY KEY (order_id),
    CONSTRAINT fk_fo_customer FOREIGN KEY (customer_key) REFERENCES dim_customer (customer_key),
    CONSTRAINT fk_fo_geo      FOREIGN KEY (customer_zip) REFERENCES dim_geography (zip_code_prefix),
    CONSTRAINT fk_fo_date     FOREIGN KEY (purchase_date_key) REFERENCES dim_date (date_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------------------------------------------------------------------
-- fact_order_items: one row per item. Use for GMV by category / seller.
-- ---------------------------------------------------------------------
CREATE TABLE fact_order_items (
    order_id           CHAR(32)       NOT NULL,
    order_item_id      SMALLINT UNSIGNED NOT NULL,
    product_key        INT UNSIGNED   NOT NULL,
    seller_key         INT UNSIGNED   NOT NULL,
    shipping_limit_at  DATETIME       NULL,
    price              DECIMAL(10,2)  NOT NULL,
    freight_value      DECIMAL(10,2)  NOT NULL,
    PRIMARY KEY (order_id, order_item_id),
    CONSTRAINT fk_foi_order   FOREIGN KEY (order_id)    REFERENCES fact_orders (order_id),
    CONSTRAINT fk_foi_product FOREIGN KEY (product_key) REFERENCES dim_product (product_key),
    CONSTRAINT fk_foi_seller  FOREIGN KEY (seller_key)  REFERENCES dim_seller (seller_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE fact_payments (
    order_id              CHAR(32)       NOT NULL,
    payment_sequential    SMALLINT UNSIGNED NOT NULL,
    payment_type          VARCHAR(20)    NOT NULL,
    payment_installments  SMALLINT UNSIGNED NOT NULL,
    payment_value         DECIMAL(10,2)  NOT NULL,
    flag_nonpositive_value TINYINT       NOT NULL,
    PRIMARY KEY (order_id, payment_sequential),
    CONSTRAINT fk_fp_order FOREIGN KEY (order_id) REFERENCES fact_orders (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Every review is kept; is_latest_for_order = 1 marks the one used for
-- order-level analysis. Comment text stays in staging (not needed here).
CREATE TABLE fact_reviews (
    review_key           INT UNSIGNED  NOT NULL AUTO_INCREMENT,
    review_id            CHAR(32)      NOT NULL,
    order_id             CHAR(32)      NOT NULL,
    review_score         TINYINT       NOT NULL,
    has_comment          TINYINT       NOT NULL,
    created_at           DATETIME      NULL,
    answered_at          DATETIME      NULL,
    is_latest_for_order  TINYINT       NOT NULL,
    PRIMARY KEY (review_key),
    UNIQUE KEY uq_fact_reviews (review_id, order_id),
    CONSTRAINT fk_fr_order FOREIGN KEY (order_id) REFERENCES fact_orders (order_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

SHOW TABLES;
