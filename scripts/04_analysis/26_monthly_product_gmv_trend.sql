/*
==========================================================================
 File     : 04_analysis/26_monthly_product_gmv_trend.sql
 Category : Analysis (Phase 3, step 2: how is revenue changing over time?)
 Purpose  : Monthly trend of the approved revenue metric, Product GMV.
              A. Month by month: orders, Product GMV, freight charged,
                 average and median order GMV, month-over-month growth.
              B. Same-period comparison: Jan-Aug 2017 vs Jan-Aug 2018
                 (a fair year-over-year test: same months, same length).
              C. Growth split: was the change driven by MORE orders or by
                 BIGGER orders?
              D. Top 10 days by Product GMV (one-day peaks such as Black
                 Friday).
 Metric   : Product GMV = SUM(order_items.price), each price rounded to
            exact cents as DECIMAL(12,2) first (file 25: the column is FLOAT
            with single-precision noise). Freight is shown separately.
            Approved by the user on 2026-12-20 (DECISION_LOG.md).
 Scope    : Orders NOT canceled or unavailable, with at least one item,
            purchased from 2017-01-01 to 2018-08-31 (20 full months; the
            2016 months and Sep-Oct 2018 are incomplete, see file 25 F).
 Month    : month of order_purchase_timestamp (when the customer bought).
 Units    : distinct order_id; money in BRL.
 When run : Read-only. Temporary table #Ord is dropped at the end.
==========================================================================
*/

SET NOCOUNT ON;

-- One row per order: Product GMV and freight, summed from exact cents
IF OBJECT_ID('tempdb..#Ord') IS NOT NULL DROP TABLE #Ord;

SELECT
    O.order_id,
    CAST(O.order_purchase_timestamp AS DATE)           AS purchase_date,
    DATEFROMPARTS(YEAR(O.order_purchase_timestamp),
                  MONTH(O.order_purchase_timestamp), 1) AS purchase_month,
    SUM(CAST(ROUND(I.price, 2)         AS DECIMAL(12,2))) AS product_gmv,
    SUM(CAST(ROUND(I.freight_value, 2) AS DECIMAL(12,2))) AS freight_charged
INTO #Ord
FROM orders O
JOIN order_items I ON I.order_id = O.order_id
WHERE O.order_status NOT IN ('canceled', 'unavailable')
  AND O.order_purchase_timestamp >= '2017-01-01'
  AND O.order_purchase_timestamp <  '2018-09-01'
GROUP BY O.order_id, CAST(O.order_purchase_timestamp AS DATE),
         DATEFROMPARTS(YEAR(O.order_purchase_timestamp), MONTH(O.order_purchase_timestamp), 1);


-- A. Monthly trend
WITH Monthly AS
(
    SELECT
        purchase_month,
        COUNT(*)              AS orders,
        SUM(product_gmv)      AS product_gmv,
        SUM(freight_charged)  AS freight_charged
    FROM #Ord
    GROUP BY purchase_month
),
Medians AS
(
    SELECT DISTINCT
        purchase_month,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY product_gmv)
            OVER (PARTITION BY purchase_month) AS median_order_gmv
    FROM #Ord
)
SELECT
    FORMAT(M.purchase_month, 'yyyy-MM')                        AS month,
    M.orders,
    M.product_gmv,
    M.freight_charged,
    CAST(M.product_gmv / M.orders AS DECIMAL(12,2))            AS avg_order_gmv,
    CAST(D.median_order_gmv AS DECIMAL(12,2))                  AS median_order_gmv,
    CAST(100.0 * (M.product_gmv - LAG(M.product_gmv) OVER (ORDER BY M.purchase_month))
         / LAG(M.product_gmv) OVER (ORDER BY M.purchase_month) AS DECIMAL(6,1)) AS gmv_mom_growth_pct,
    CAST(100.0 * M.freight_charged / M.product_gmv AS DECIMAL(5,1))           AS freight_pct_of_gmv
FROM Monthly M
JOIN Medians D ON D.purchase_month = M.purchase_month
ORDER BY M.purchase_month;


-- B. Same-period comparison: Jan-Aug 2017 vs Jan-Aug 2018
SELECT
    YEAR(purchase_month)                                  AS year,
    COUNT(*)                                              AS orders,
    SUM(product_gmv)                                      AS product_gmv,
    SUM(freight_charged)                                  AS freight_charged,
    CAST(SUM(product_gmv) / COUNT(*) AS DECIMAL(12,2))    AS avg_order_gmv
FROM #Ord
WHERE MONTH(purchase_month) BETWEEN 1 AND 8
GROUP BY YEAR(purchase_month)
ORDER BY year;


-- C. Growth split, Jan-Aug 2018 vs Jan-Aug 2017:
--    GMV = orders x average order GMV, so growth comes from one or both.
WITH Y AS
(
    SELECT
        SUM(CASE WHEN YEAR(purchase_month) = 2017 THEN 1 ELSE 0 END)           AS orders_2017,
        SUM(CASE WHEN YEAR(purchase_month) = 2018 THEN 1 ELSE 0 END)           AS orders_2018,
        SUM(CASE WHEN YEAR(purchase_month) = 2017 THEN product_gmv ELSE 0 END) AS gmv_2017,
        SUM(CASE WHEN YEAR(purchase_month) = 2018 THEN product_gmv ELSE 0 END) AS gmv_2018
    FROM #Ord
    WHERE MONTH(purchase_month) BETWEEN 1 AND 8
)
SELECT
    CAST(100.0 * (gmv_2018 - gmv_2017) / gmv_2017 AS DECIMAL(6,1))          AS gmv_growth_pct,
    CAST(100.0 * (orders_2018 - orders_2017) / orders_2017 AS DECIMAL(6,1)) AS order_growth_pct,
    CAST(100.0 * ((gmv_2018 / orders_2018) - (gmv_2017 / orders_2017))
         / (gmv_2017 / orders_2017) AS DECIMAL(6,1))                         AS avg_order_gmv_growth_pct
FROM Y;


-- D. Top 10 days by Product GMV
SELECT TOP 10
    purchase_date,
    DATENAME(WEEKDAY, purchase_date) AS weekday,
    COUNT(*)                         AS orders,
    SUM(product_gmv)                 AS product_gmv
FROM #Ord
GROUP BY purchase_date
ORDER BY product_gmv DESC;


-- Check: the 20-month total must equal file 25 E ("Excluding canceled and
-- unavailable", 13,494,400.74) minus the orders outside the window.
SELECT COUNT(*) AS orders_in_window, SUM(product_gmv) AS product_gmv_in_window
FROM #Ord;


DROP TABLE #Ord;
