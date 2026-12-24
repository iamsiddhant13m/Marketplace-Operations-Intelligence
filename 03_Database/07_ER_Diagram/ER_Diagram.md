# Database Architecture & ER Diagram

## 1. Layers

| Schema | Purpose | Rules |
|---|---|---|
| `marketplace_raw` | Exact copy of the CSVs | All columns text; add `_source_file`, `_loaded_at`; never updated after load |
| `marketplace_staging` | Typed, standardised, validated | `stg_*` tables; `_src_row_id` links each row to raw; `dq_issue_log` records every problem found and what we did; `etl_run_log` records runs |
| `marketplace_analytics` | Business-ready star schema + views | Dimensions + facts; surrogate keys on dims; FK + indexes; order-grain fact is pre-aggregated |

## 2. Grain of every table (the rule that prevents double counting)

| Table | One row per | Join safely to |
|---|---|---|
| `dim_customer` | `customer_unique_id` (a person) | `fact_orders.customer_key` |
| `dim_seller` | seller | `fact_order_items.seller_key` |
| `dim_product` | product | `fact_order_items.product_key` |
| `dim_geography` | zip-code prefix (avg lat/lng) | customer / seller zip keys |
| `dim_date` | calendar date | any `*_date_key` |
| `fact_orders` | **order** | dims above; payments/items/reviews already rolled up into columns |
| `fact_order_items` | **item within an order** | dims; `fact_orders` on `order_id` (many-to-one) |
| `fact_payments` | **payment record** | `fact_orders` on `order_id` |
| `fact_reviews` | **review** | `fact_orders` on `order_id` |

### Fan-out rules
1. **Never join `fact_order_items` to `fact_payments` (or `fact_reviews`) directly**: an order with 3 items and 2 payments becomes 6 rows and every sum is wrong.
2. To combine levels, **aggregate each to order level first**, then join on `order_id`. `fact_orders` already carries `item_value`, `freight_value`, `item_count`, `payment_value_total`, `review_score_latest`.
3. Order-level KPIs (orders, on-time %, cancellation %) come from `fact_orders` only. Item-level KPIs (GMV by category/seller) come from `fact_order_items`.
4. Always run the reconciliation checks in `06_Data_Validation.sql` after any new join.

## 3. `fact_orders` key columns
`order_id` (PK) · `customer_id` (degenerate) · `customer_key` · `customer_geo_key` · `purchase_date_key` · `order_status` · lifecycle timestamps · `estimated_delivery_date` · **derived:** `delivery_days`, `delay_days`, `is_delivered`, `is_late`, `is_cancelled`, `is_unavailable` · **rolled-up:** `item_count`, `seller_count`, `item_value`, `freight_value`, `order_value_incl_freight`, `payment_count`, `payment_value_total`, `review_score_latest`, `has_review`

`is_late` is only defined for delivered orders with both dates (NULL otherwise, not 0).

## 4. ER diagram (analytics layer)

```mermaid
erDiagram
    dim_customer ||--o{ fact_orders : "places"
    dim_geography ||--o{ fact_orders : "ship-to area"
    dim_date ||--o{ fact_orders : "purchase date"
    fact_orders ||--|{ fact_order_items : "contains"
    fact_orders ||--o{ fact_payments : "paid by"
    fact_orders ||--o{ fact_reviews : "reviewed in"
    dim_product ||--o{ fact_order_items : "is"
    dim_seller ||--o{ fact_order_items : "sold by"
    dim_geography ||--o{ dim_seller : "located in"
    dim_geography ||--o{ dim_customer : "located in"

    dim_customer {
        int customer_key PK
        char customer_unique_id UK
        char zip_code_prefix FK
        varchar city
        char state
    }
    dim_seller {
        int seller_key PK
        char seller_id UK
        char zip_code_prefix FK
        varchar city
        char state
    }
    dim_product {
        int product_key PK
        char product_id UK
        varchar category_pt
        varchar category_en
        int weight_g
        int length_cm
        int height_cm
        int width_cm
    }
    dim_geography {
        char zip_code_prefix PK
        decimal avg_lat
        decimal avg_lng
        varchar city
        char state
        varchar macro_region
    }
    dim_date {
        int date_key PK
        date full_date
        int year
        int quarter
        int month
        char year_month
        int day_of_week
        bool is_weekend
    }
    fact_orders {
        char order_id PK
        int customer_key FK
        char customer_zip FK
        int purchase_date_key FK
        varchar order_status
        datetime purchased_at
        datetime delivered_customer_at
        date estimated_delivery_date
        int delivery_days
        int delay_days
        bool is_late
        int item_count
        decimal item_value
        decimal freight_value
        decimal payment_value_total
        tinyint review_score_latest
    }
    fact_order_items {
        char order_id PK
        int order_item_id PK
        int product_key FK
        int seller_key FK
        datetime shipping_limit_date
        decimal price
        decimal freight_value
    }
    fact_payments {
        char order_id PK
        int payment_sequential PK
        varchar payment_type
        int installments
        decimal payment_value
    }
    fact_reviews {
        int review_key PK
        char review_id
        char order_id FK
        tinyint review_score
        datetime created_at
        datetime answered_at
        bool is_latest_for_order
    }
```

## 5. Raw → staging → analytics lineage

| Raw | Staging | Analytics |
|---|---|---|
| raw_orders | stg_orders | fact_orders |
| raw_order_items | stg_order_items | fact_order_items (+ rolled into fact_orders) |
| raw_order_payments | stg_order_payments | fact_payments (+ rolled into fact_orders) |
| raw_order_reviews | stg_order_reviews | fact_reviews (+ latest score into fact_orders) |
| raw_customers | stg_customers | dim_customer |
| raw_sellers | stg_sellers | dim_seller |
| raw_products + raw_category_translation | stg_products | dim_product |
| raw_geolocation | stg_geolocation (deduped per prefix) | dim_geography |
| (generated) | (none) | dim_date |

## 6. Design notes (explain these in interviews)
- **Why `fact_orders` is pre-aggregated:** it gives one trustworthy row per order for order-level KPIs and removes the temptation to join items × payments.
- **Why `dim_customer` is at `customer_unique_id`:** `customer_id` changes per order, so it can't identify repeat buyers. If one person has different addresses across orders, the order-level location lives on `fact_orders` (`customer_zip`), not the dimension.
- **Why geography is aggregated:** geolocation has many coordinates per prefix; we use the average only for map placement and say so.
- **Open items decided in Phase 1/3 from real data:** how to treat duplicate `review_id`s, orders without items, categories missing from the translation table, and zero-value payments. Each goes in `Decision_Log.md`.

## 7. As-built notes (Phase 4)
- Built by `04_Create_Analytics_Tables.sql` (structure), `04b_Load_Analytics.sql` (load), `05_Create_Indexes.sql` (extra indexes); checked by Part 3 of `06_Data_Validation.sql`.
- `dim_geography` includes prefixes missing from geolocation (`has_coordinates = 0`), so all geography links are real foreign keys (D-021).
- `dim_customer.state` = latest order's state; `fact_orders.customer_state` = that order's own state (D-022).
- NULL conventions: `is_late`/`delay_days` NULL unless delivered with a date; `item_value` NULL when the order has no items (D-023).
