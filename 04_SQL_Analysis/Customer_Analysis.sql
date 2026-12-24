-- =====================================================================
-- Customer_Analysis.sql  (Module E: Customer Intelligence)
-- Person = customer_unique_id (customer_key in dim_customer), never customer_id (D-004).
-- D-025: "purchases" for repeat/RFM/cohort = orders that are NOT cancelled and NOT unavailable.
-- Notes per query: Question / Logic / Grain / Label / Check / Limits.
-- =====================================================================
USE marketplace_analytics;

-- ---------------------------------------------------------------------
-- C1  One-time vs repeat customers
-- Question: How many customers come back? (Q9, H5)
-- Logic   : Count purchases per customer_key, then split 1 vs 2+; show GMV share.
-- Grain   : customer (person).
-- Label   : Observed counts; shares = Derived.
-- Check   : customers_total = distinct customer_key with at least one purchase.
-- Limits  : The data covers about 2 years, so "one-time" may include people who return later.
-- ---------------------------------------------------------------------
WITH per_customer AS (
    SELECT customer_key, COUNT(*) AS purchases, SUM(COALESCE(item_value, 0)) AS gmv
    FROM fact_orders
    WHERE is_cancelled = 0 AND is_unavailable = 0
    GROUP BY customer_key
)
SELECT CASE WHEN purchases = 1 THEN '1 purchase'
            WHEN purchases = 2 THEN '2 purchases'
            WHEN purchases = 3 THEN '3 purchases'
            ELSE '4+ purchases' END AS purchase_group,
       COUNT(*) AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers,
       SUM(purchases) AS purchases_total,
       ROUND(SUM(gmv), 2) AS gmv,
       ROUND(100 * SUM(gmv) / SUM(SUM(gmv)) OVER (), 2) AS pct_of_gmv
FROM per_customer
GROUP BY purchase_group
ORDER BY purchase_group;

-- ---------------------------------------------------------------------
-- C2  RFM segmentation
-- Question: Which customers are recent, frequent, high-value?
-- Logic   : Recency = days from last purchase to (latest date in data + 1). Frequency = purchases.
--           Monetary = item value (no freight). R and M use NTILE(5) (5 = best). F is
--           1 / 2 / 3+ because 97% of people buy once, so quintiles on F would be meaningless.
-- Grain   : customer.
-- Label   : Derived. Segments are analyst-defined labels, not observed facts.
-- Check   : segment customers add up to C1 customers.
-- Limits  : NTILE splits ties arbitrarily; monetary scores near the boundaries can differ
--           between runs of different engines. Treat segments as indicative.
-- ---------------------------------------------------------------------
WITH ref AS (SELECT DATE(MAX(purchased_at)) + INTERVAL 1 DAY AS ref_date FROM fact_orders),
base AS (
    SELECT o.customer_key,
           DATEDIFF((SELECT ref_date FROM ref), DATE(MAX(o.purchased_at))) AS recency_days,
           COUNT(*) AS frequency,
           SUM(COALESCE(o.item_value, 0)) AS monetary
    FROM fact_orders o
    WHERE o.is_cancelled = 0 AND o.is_unavailable = 0 AND o.purchased_at IS NOT NULL
    GROUP BY o.customer_key
), scored AS (
    SELECT base.*,
           NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
           LEAST(frequency, 3) AS f_score,
           NTILE(5) OVER (ORDER BY monetary) AS m_score
    FROM base
), labelled AS (
    SELECT scored.*,
           CASE WHEN f_score >= 2 AND r_score >= 4 THEN '1) Repeat - recent'
                WHEN f_score >= 2 THEN '2) Repeat - lapsed'
                WHEN r_score >= 4 AND m_score >= 4 THEN '3) One-time high value - recent'
                WHEN m_score >= 4 THEN '4) One-time high value - lapsed'
                WHEN r_score >= 4 THEN '5) One-time lower value - recent'
                ELSE '6) One-time lower value - lapsed' END AS segment
    FROM scored
)
SELECT segment,
       COUNT(*) AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS pct_of_customers,
       ROUND(AVG(recency_days), 1) AS avg_recency_days,
       ROUND(AVG(frequency), 2) AS avg_purchases,
       ROUND(AVG(monetary), 2) AS avg_item_value,
       ROUND(SUM(monetary), 2) AS total_item_value
FROM labelled
GROUP BY segment
ORDER BY segment;

-- ---------------------------------------------------------------------
-- C3  Monthly cohort retention
-- Question: Of customers who first bought in month M, how many bought again 1, 2, 3, 6 months later?
-- Logic   : Cohort = month of a customer's first purchase. For every purchase compute the
--           month offset from cohort start; count DISTINCT customers active at each offset.
-- Grain   : cohort month x offset.
-- Label   : Derived.
-- Check   : cohort_size over all cohorts = number of customers with a purchase.
-- Limits  : Retention is tiny in this data (most people buy once). Only cohorts 2017-01 to
--           2018-08 shown; late cohorts have no time to return, so offsets 3/6 stay low.
-- ---------------------------------------------------------------------
WITH purchases AS (
    SELECT customer_key, DATE_FORMAT(purchased_at, '%Y-%m-01') AS purchase_month
    FROM fact_orders
    WHERE is_cancelled = 0 AND is_unavailable = 0 AND purchased_at IS NOT NULL
), cohorts AS (
    SELECT customer_key, MIN(purchase_month) AS cohort_month FROM purchases GROUP BY customer_key
), activity AS (
    SELECT c.cohort_month, c.customer_key,
           TIMESTAMPDIFF(MONTH, c.cohort_month, p.purchase_month) AS month_offset
    FROM cohorts c
    JOIN purchases p ON p.customer_key = c.customer_key
)
SELECT DATE_FORMAT(cohort_month, '%Y-%m') AS cohort,
       COUNT(DISTINCT CASE WHEN month_offset = 0 THEN customer_key END) AS cohort_size,
       ROUND(100 * COUNT(DISTINCT CASE WHEN month_offset = 1 THEN customer_key END)
             / COUNT(DISTINCT CASE WHEN month_offset = 0 THEN customer_key END), 2) AS back_after_1m_pct,
       ROUND(100 * COUNT(DISTINCT CASE WHEN month_offset = 2 THEN customer_key END)
             / COUNT(DISTINCT CASE WHEN month_offset = 0 THEN customer_key END), 2) AS back_after_2m_pct,
       ROUND(100 * COUNT(DISTINCT CASE WHEN month_offset = 3 THEN customer_key END)
             / COUNT(DISTINCT CASE WHEN month_offset = 0 THEN customer_key END), 2) AS back_after_3m_pct,
       ROUND(100 * COUNT(DISTINCT CASE WHEN month_offset = 6 THEN customer_key END)
             / COUNT(DISTINCT CASE WHEN month_offset = 0 THEN customer_key END), 2) AS back_after_6m_pct
FROM activity
WHERE cohort_month BETWEEN '2017-01-01' AND '2018-08-01'
GROUP BY cohort_month
ORDER BY cohort_month;
