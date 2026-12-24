# Dataset Inventory & Data Dictionary Template

Source: https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce (check the licence on that page before redistributing).
**Columns below are the published schema as I know it. Row counts, null %, ranges and quality flags are left blank on purpose: Phase 1 fills them from the real files.**

## 1. File inventory

| # | File | Natural grain | Expected key | Role | Rows (Phase 1) | SHA-256 (Phase 1) |
|---|---|---|---|---|---|---|
| 1 | olist_orders_dataset.csv | 1 row per order | order_id | Order header + lifecycle timestamps | | |
| 2 | olist_order_items_dataset.csv | 1 row per item in an order | (order_id, order_item_id) | Item value, freight, seller, product | | |
| 3 | olist_customers_dataset.csv | 1 row per **customer_id** (per order) | customer_id | Maps to person via customer_unique_id | | |
| 4 | olist_sellers_dataset.csv | 1 row per seller | seller_id | Seller location | | |
| 5 | olist_products_dataset.csv | 1 row per product | product_id | Category, size, weight | | |
| 6 | olist_order_payments_dataset.csv | 1 row per payment record | (order_id, payment_sequential) | Payment type/value | | |
| 7 | olist_order_reviews_dataset.csv | 1 row per review | review_id *(uniqueness to verify)* | Score + comments | | |
| 8 | olist_geolocation_dataset.csv | Many rows per zip prefix | none | Lat/lng by zip prefix | | |
| 9 | product_category_name_translation.csv | 1 row per category | product_category_name | PT → EN names | | |

## 2. Relationship map (to be verified in Phase 1)
- orders.customer_id → customers.customer_id
- order_items.order_id → orders.order_id · order_items.product_id → products · order_items.seller_id → sellers
- payments.order_id, reviews.order_id → orders.order_id
- customers/sellers zip prefix → geolocation zip prefix (many-to-one after aggregation)
- products.product_category_name → translation.product_category_name

## 3. Data dictionary template
Columns: **Table · Column · Source type · Target type (staging) · Description · Nullable? · Quality notes (Phase 1) · Transformation (Phase 3)**

### orders
| Column | Description | Target type |
|---|---|---|
| order_id | Unique order identifier | CHAR(32) |
| customer_id | Per-order customer key | CHAR(32) |
| order_status | Lifecycle status | VARCHAR(20) |
| order_purchase_timestamp | Purchase time | DATETIME |
| order_approved_at | Payment approval time | DATETIME |
| order_delivered_carrier_date | Handed to carrier | DATETIME |
| order_delivered_customer_date | Delivered to customer | DATETIME |
| order_estimated_delivery_date | Promised delivery date | DATE/DATETIME |

### order_items
| Column | Description | Target type |
|---|---|---|
| order_id | FK to orders | CHAR(32) |
| order_item_id | Item sequence within order | INT |
| product_id | FK to products | CHAR(32) |
| seller_id | FK to sellers | CHAR(32) |
| shipping_limit_date | Seller's carrier hand-off deadline | DATETIME |
| price | Item price | DECIMAL(10,2) |
| freight_value | Freight charged for the item | DECIMAL(10,2) |

### customers
| Column | Description | Target type |
|---|---|---|
| customer_id | Per-order key (joins to orders) | CHAR(32) |
| customer_unique_id | **Person-level key** | CHAR(32) |
| customer_zip_code_prefix | Zip prefix (keep as text; leading zeros) | CHAR(5) |
| customer_city | City | VARCHAR(100) |
| customer_state | State code | CHAR(2) |

### sellers
| Column | Description | Target type |
|---|---|---|
| seller_id | Seller key | CHAR(32) |
| seller_zip_code_prefix | Zip prefix | CHAR(5) |
| seller_city | City | VARCHAR(100) |
| seller_state | State code | CHAR(2) |

### products
| Column | Description | Target type |
|---|---|---|
| product_id | Product key | CHAR(32) |
| product_category_name | Category (Portuguese) | VARCHAR(100) |
| product_name_lenght | Name length *(source spelling "lenght")* | INT |
| product_description_lenght | Description length *(source spelling)* | INT |
| product_photos_qty | Number of photos | INT |
| product_weight_g | Weight (g) | INT |
| product_length_cm / height_cm / width_cm | Package dimensions | INT |

### order_payments
| Column | Description | Target type |
|---|---|---|
| order_id | FK to orders | CHAR(32) |
| payment_sequential | Payment sequence within order | INT |
| payment_type | Method | VARCHAR(20) |
| payment_installments | Instalments | INT |
| payment_value | Amount paid | DECIMAL(10,2) |

### order_reviews
| Column | Description | Target type |
|---|---|---|
| review_id | Review identifier | CHAR(32) |
| order_id | FK to orders | CHAR(32) |
| review_score | 1–5 | TINYINT |
| review_comment_title | Optional title | TEXT |
| review_comment_message | Optional comment | TEXT |
| review_creation_date | Survey sent | DATETIME |
| review_answer_timestamp | Survey answered | DATETIME |

### geolocation
| Column | Description | Target type |
|---|---|---|
| geolocation_zip_code_prefix | Zip prefix | CHAR(5) |
| geolocation_lat / geolocation_lng | Coordinates | DECIMAL(9,6) |
| geolocation_city / geolocation_state | Place | VARCHAR / CHAR(2) |

### product_category_name_translation
| Column | Description | Target type |
|---|---|---|
| product_category_name | Portuguese name | VARCHAR(100) |
| product_category_name_english | English name | VARCHAR(100) |

## 4. Data-quality checklist for Phase 1 (what we will test, not what we assume)
1. Row counts and uniqueness of each expected key.
2. Orphan keys across every relationship above.
3. Null patterns by `order_status` (undelivered orders should have null delivery dates; do any delivered orders lack one?).
4. Orders without items; orders without payments; orders without reviews.
5. Orders with multiple reviews, duplicate `review_id`s.
6. Orders with multiple sellers / payment records.
7. Time part of `order_estimated_delivery_date` (is it midnight?).
8. Date range and sparse months at both ends.
9. Products with missing category; categories absent from the translation table.
10. Zip prefixes with leading zeros preserved; geolocation duplicates per prefix; state mismatches.
11. Zero/negative prices, payment values, freight; extreme outliers.
12. Whether `payment_value` sums reconcile to `price + freight` per order (and by how much).
