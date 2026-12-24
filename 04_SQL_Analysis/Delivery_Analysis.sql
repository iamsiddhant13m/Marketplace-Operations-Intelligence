-- =====================================================================
-- Delivery_Analysis.sql  (Module C: Delivery & Fulfilment)
-- Late = delivery DATE > estimated delivery date (D-003), delivered orders with a date only.
-- Notes per query: Question / Logic / Grain / Label / Check / Limits.
-- =====================================================================
USE marketplace_analytics;

-- ---------------------------------------------------------------------
-- D1  On-time vs late KPIs
-- Question: What share of deliveries miss the promise, and by how much?
-- Logic   : Use is_late / delay_days from fact_orders (NULL unless delivered with a date).
-- Grain   : order.
-- Label   : Derived.
-- Check   : orders_measured = 96,470 (Part 3 check 3.5).
-- Limits  : The estimate is set by the platform, so a "late" order may still be fast.
-- ---------------------------------------------------------------------
SELECT COUNT(is_late) AS orders_measured,
       SUM(is_late) AS late_orders,
       ROUND(100 * SUM(is_late) / COUNT(is_late), 2) AS late_pct,
       ROUND(100 - 100 * SUM(is_late) / COUNT(is_late), 2) AS on_time_pct,
       ROUND(AVG(delivery_days), 2) AS avg_delivery_days,
       ROUND(AVG(CASE WHEN is_late = 1 THEN delay_days END), 2) AS avg_days_late_when_late,
       ROUND(AVG(CASE WHEN is_late = 0 THEN -delay_days END), 2) AS avg_days_early_when_on_time,
       ROUND(AVG(DATEDIFF(estimated_delivery_date, DATE(purchased_at))), 2) AS avg_promised_days
FROM fact_orders
WHERE is_late IS NOT NULL;

-- ---------------------------------------------------------------------
-- D2  Estimated vs actual delivery time by month, with rolling average
-- Question: Are promises getting more or less accurate over time?
-- Logic   : Monthly averages of actual and promised days; rolling 3-month average of the
--           monthly late %. The rolling figure averages monthly rates (unweighted).
-- Grain   : purchase month (delivered orders with a date).
-- Label   : Derived.
-- Check   : monthly orders_measured add up to 96,470.
-- Limits  : Use only the solid window for conclusions (D-011).
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT d.month_label,
           COUNT(*) AS orders_measured,
           AVG(f.delivery_days) AS avg_actual_days,
           AVG(DATEDIFF(f.estimated_delivery_date, DATE(f.purchased_at))) AS avg_promised_days,
           100 * SUM(f.is_late) / COUNT(*) AS late_pct
    FROM fact_orders f
    JOIN dim_date d ON d.date_key = f.purchase_date_key
    WHERE f.is_late IS NOT NULL
    GROUP BY d.month_label
)
SELECT month_label,
       orders_measured,
       ROUND(avg_actual_days, 2) AS avg_actual_days,
       ROUND(avg_promised_days, 2) AS avg_promised_days,
       ROUND(late_pct, 2) AS late_pct,
       ROUND(AVG(late_pct) OVER (ORDER BY month_label ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS late_pct_rolling_3m,
       IF(month_label BETWEEN '2017-01' AND '2018-08', 'yes', 'no (sparse)') AS in_solid_window
FROM monthly
ORDER BY month_label;

-- ---------------------------------------------------------------------
-- D3  Delay-bucket distribution
-- Question: When orders are late, is it by a day or by weeks?
-- Logic   : CASE buckets on delay_days (delivery date minus estimated date).
-- Grain   : order.
-- Label   : Derived.
-- Check   : bucket counts add up to 96,470.
-- Limits  : Day-level only; dates have no time of day on the estimate side.
-- ---------------------------------------------------------------------
SELECT bucket,
       COUNT(*) AS orders,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_orders
FROM (
    SELECT CASE
             WHEN delay_days <= -8 THEN '1) 8+ days early'
             WHEN delay_days BETWEEN -7 AND -1 THEN '2) 1-7 days early'
             WHEN delay_days = 0 THEN '3) on the estimated date'
             WHEN delay_days BETWEEN 1 AND 3 THEN '4) 1-3 days late'
             WHEN delay_days BETWEEN 4 AND 7 THEN '5) 4-7 days late'
             WHEN delay_days BETWEEN 8 AND 14 THEN '6) 8-14 days late'
             ELSE '7) 15+ days late'
           END AS bucket
    FROM fact_orders WHERE is_late IS NOT NULL
) b
GROUP BY bucket
ORDER BY bucket;

-- ---------------------------------------------------------------------
-- D4  Delay vs review score
-- Question: Do late deliveries get worse reviews? (feeds hypothesis H1)
-- Logic   : Order-level join is safe because fact_orders already holds ONE latest
--           review score per order (D-005). Compare by delay group.
-- Grain   : delivered orders that have a review.
-- Label   : Derived; association only, NOT proof of cause.
-- Check   : orders_with_review adds up to delivered-with-date orders that have a score.
-- Limits  : Reviewers self-select; late orders may differ by region/seller/category.
-- ---------------------------------------------------------------------
SELECT CASE WHEN delay_days <= 0 THEN '1) on time or early'
            WHEN delay_days BETWEEN 1 AND 3 THEN '2) 1-3 days late'
            WHEN delay_days BETWEEN 4 AND 7 THEN '3) 4-7 days late'
            WHEN delay_days BETWEEN 8 AND 14 THEN '4) 8-14 days late'
            ELSE '5) 15+ days late' END AS delay_group,
       COUNT(*) AS orders_with_review,
       ROUND(AVG(review_score_latest), 3) AS avg_review_score,
       ROUND(100 * SUM(review_score_latest <= 2) / COUNT(*), 2) AS pct_1_2_stars,
       ROUND(100 * SUM(review_score_latest = 5) / COUNT(*), 2) AS pct_5_stars
FROM fact_orders
WHERE is_late IS NOT NULL AND review_score_latest IS NOT NULL
GROUP BY delay_group
ORDER BY delay_group;
