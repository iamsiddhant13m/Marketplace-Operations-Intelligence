-- =====================================================================
-- Order_Analysis.sql  (Module B: Order Performance)
-- Notes per query: Question / Logic / Grain / Label / Check / Limits.
-- =====================================================================
USE marketplace_analytics;

-- ---------------------------------------------------------------------
-- O1  Order status distribution
-- Question: What happens to orders? What share is cancelled or unavailable?
-- Logic   : Count by status with conditional totals of item value.
-- Grain   : order.
-- Label   : counts = Observed; pct = Derived; item_value_exposure = EXPOSURE (not lost revenue).
-- Check   : orders add up to 99,441 (all rows in fact_orders).
-- Limits  : Many cancelled/unavailable orders have no item rows, so their item value is
--           understated (D-010); payment_value_total is shown as the second view.
-- ---------------------------------------------------------------------
SELECT order_status,
       COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders,
       SUM(has_items) AS orders_with_items,
       ROUND(SUM(item_value), 2) AS item_value_exposure,
       ROUND(SUM(payment_value_total), 2) AS payment_value_exposure
FROM fact_orders
GROUP BY order_status
ORDER BY orders DESC;

-- ---------------------------------------------------------------------
-- O2  Monthly orders and cancellation rate
-- Question: Is cancellation getting better or worse over time?
-- Logic   : Group by purchase month; conditional counts of cancelled / unavailable.
-- Grain   : month.
-- Label   : counts = Observed; rates = Derived.
-- Check   : monthly orders add up to total orders that have a purchase date.
-- Limits  : Small months (2016, late 2018) give jumpy rates; use in_solid_window = yes.
-- ---------------------------------------------------------------------
SELECT d.month_label,
       COUNT(*) AS orders,
       SUM(f.is_cancelled) AS cancelled,
       SUM(f.is_unavailable) AS unavailable,
       ROUND(100 * SUM(f.is_cancelled) / COUNT(*), 2) AS cancel_rate_pct,
       ROUND(100 * SUM(f.is_unavailable) / COUNT(*), 2) AS unavailable_rate_pct,
       IF(d.month_label BETWEEN '2017-01' AND '2018-08', 'yes', 'no (sparse)') AS in_solid_window
FROM fact_orders f
JOIN dim_date d ON d.date_key = f.purchase_date_key
GROUP BY d.month_label
ORDER BY d.month_label;

-- ---------------------------------------------------------------------
-- O3  Lifecycle stage durations
-- Question: Where does time go between purchase and delivery?
-- Logic   : Day differences between consecutive timestamps. A stage is counted only
--           when both timestamps exist and the gap is not negative (negative = date
--           anomaly, D-013). Anomalies are counted, not corrected.
-- Grain   : delivered orders.
-- Label   : Derived (averages); anomaly counts = Observed.
-- Check   : stage n + anomalies + missing = delivered orders (96,478).
-- Limits  : Averages only (MySQL has no median). Medians come from Python in Phase 6.
-- ---------------------------------------------------------------------
SELECT stage,
       COUNT(valid_days) AS orders_used,
       ROUND(AVG(valid_days), 2) AS avg_days,
       MIN(valid_days) AS min_days,
       MAX(valid_days) AS max_days,
       SUM(is_negative) AS negative_gap_anomalies
FROM (
    SELECT 'purchase -> approval' AS stage,
           IF(TIMESTAMPDIFF(SECOND, purchased_at, approved_at) >= 0,
              TIMESTAMPDIFF(SECOND, purchased_at, approved_at) / 86400, NULL) AS valid_days,
           (TIMESTAMPDIFF(SECOND, purchased_at, approved_at) < 0) AS is_negative
    FROM fact_orders WHERE is_delivered = 1
    UNION ALL
    SELECT 'approval -> carrier pickup',
           IF(TIMESTAMPDIFF(SECOND, approved_at, delivered_carrier_at) >= 0,
              TIMESTAMPDIFF(SECOND, approved_at, delivered_carrier_at) / 86400, NULL),
           (TIMESTAMPDIFF(SECOND, approved_at, delivered_carrier_at) < 0)
    FROM fact_orders WHERE is_delivered = 1
    UNION ALL
    SELECT 'carrier pickup -> customer',
           IF(TIMESTAMPDIFF(SECOND, delivered_carrier_at, delivered_customer_at) >= 0,
              TIMESTAMPDIFF(SECOND, delivered_carrier_at, delivered_customer_at) / 86400, NULL),
           (TIMESTAMPDIFF(SECOND, delivered_carrier_at, delivered_customer_at) < 0)
    FROM fact_orders WHERE is_delivered = 1
    UNION ALL
    SELECT 'purchase -> customer (total)',
           IF(TIMESTAMPDIFF(SECOND, purchased_at, delivered_customer_at) >= 0,
              TIMESTAMPDIFF(SECOND, purchased_at, delivered_customer_at) / 86400, NULL),
           (TIMESTAMPDIFF(SECOND, purchased_at, delivered_customer_at) < 0)
    FROM fact_orders WHERE is_delivered = 1
) s
GROUP BY stage
ORDER BY FIELD(stage, 'purchase -> approval', 'approval -> carrier pickup',
                      'carrier pickup -> customer', 'purchase -> customer (total)');
