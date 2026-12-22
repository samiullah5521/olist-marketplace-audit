/*
==========================================================================
 File     : 04_analysis/31_cohort_retention.sql
 Category : Analysis (Phase 6: do customers from each month come back,
            and is it getting better or worse?)
 Purpose  : A cohort = all customers whose FIRST order was in the same
            month. Following each cohort over time shows retention.
              P. Checks (customers, cohorts, GMV vs Phase 3/5).
              A. Cohort size and first-order profile (value, % late).
              B. Retention matrix: % of each cohort that ordered again in
                 month 1, 2, ... 12 after the first month.
              C. Fair return rates: came back within 90 and 180 days, per
                 cohort, next to that cohort's % late first orders.
              D. Average retention curve (all cohorts, weighted).
              E. Revenue retention: extra GMV per customer from returns
                 within 180 days, per cohort.
 Customer : customers.customer_unique_id (as Phase 5).
 Scope    : Orders not canceled/unavailable. A customer's first order is
            found over ALL such orders (from 2016), so customers who first
            bought in 2016 are left out instead of being wrongly treated as
            new in 2017. Cohorts = Jan 2017 to Aug 2018; returns counted up
            to 2018-08-31.
 Return   : An order on a LATER DAY than the first order (same as Phase 5:
            same-day 2nd orders are usually one shopping trip).
 Month k  : Calendar months after the first-order month (k = 0 is the
            first month itself).
 Fairness : A cell is only filled when the whole month k is inside the
            data; later cohorts have fewer months, so their cells are
            NULL, not 0. Section C uses fixed day windows (90 / 180 days)
            and only cohorts that had the full window.
 Money    : Product GMV = SUM(price) as DECIMAL(12,2); not profit.
 Caution  : Cohort differences go WITH events (e.g. late deliveries);
            they do not prove cause.
 When run : Read-only. Temporary tables are dropped at the end.
==========================================================================
*/

SET NOCOUNT ON;

-- All valid orders (all years) with customer, value and lateness
IF OBJECT_ID('tempdb..#AllOrd') IS NOT NULL DROP TABLE #AllOrd;
SELECT
    O.order_id,
    C.customer_unique_id,
    O.order_purchase_timestamp                                     AS purchased_at,
    CASE WHEN O.order_delivered_customer_date IS NULL THEN NULL
         WHEN CAST(O.order_delivered_customer_date AS DATE) > O.order_estimated_delivery_date THEN 1
         ELSE 0 END                                                AS is_late
INTO #AllOrd
FROM orders O
JOIN customers C ON C.customer_id = O.customer_id
WHERE O.order_status NOT IN ('canceled', 'unavailable')
  AND O.order_purchase_timestamp < '2018-09-01';

IF OBJECT_ID('tempdb..#Val') IS NOT NULL DROP TABLE #Val;
SELECT I.order_id, SUM(CAST(ROUND(I.price, 2) AS DECIMAL(12,2))) AS order_gmv
INTO #Val
FROM order_items I
JOIN #AllOrd A ON A.order_id = I.order_id
GROUP BY I.order_id;

IF OBJECT_ID('tempdb..#O') IS NOT NULL DROP TABLE #O;
SELECT
    A.*,
    COALESCE(V.order_gmv, 0)                                                                     AS order_gmv,
    ROW_NUMBER() OVER (PARTITION BY A.customer_unique_id ORDER BY A.purchased_at, A.order_id)   AS order_no
INTO #O
FROM #AllOrd A
LEFT JOIN #Val V ON V.order_id = A.order_id;

-- One row per customer: first order facts and cohort month
IF OBJECT_ID('tempdb..#Cust') IS NOT NULL DROP TABLE #Cust;
SELECT
    customer_unique_id,
    purchased_at                                                   AS first_at,
    CAST(purchased_at AS DATE)                                     AS first_date,
    DATEFROMPARTS(YEAR(purchased_at), MONTH(purchased_at), 1)      AS cohort,
    order_gmv                                                      AS first_gmv,
    is_late                                                        AS first_late
INTO #Cust
FROM #O
WHERE order_no = 1;

-- Return orders: a later order on a later DAY than the first order
IF OBJECT_ID('tempdb..#Ret') IS NOT NULL DROP TABLE #Ret;
SELECT
    C.customer_unique_id,
    C.cohort,
    O.order_gmv,
    DATEDIFF(DAY, C.first_date, CAST(O.purchased_at AS DATE))      AS days_after,
    DATEDIFF(MONTH, C.cohort, O.purchased_at)                      AS month_k
INTO #Ret
FROM #Cust C
JOIN #O O ON O.customer_unique_id = C.customer_unique_id
WHERE O.order_no > 1
  AND CAST(O.purchased_at AS DATE) > C.first_date;

-- Keep only cohorts Jan 2017 - Aug 2018
DELETE FROM #Cust WHERE cohort < '2017-01-01';
DELETE FROM #Ret  WHERE cohort < '2017-01-01';


-- P. Checks
SELECT
    (SELECT COUNT(*) FROM #Cust)                                         AS cohort_customers,
    (SELECT COUNT(DISTINCT cohort) FROM #Cust)                           AS cohorts,
    (SELECT COUNT(DISTINCT customer_unique_id) FROM #O
      WHERE purchased_at < '2017-01-01')                                 AS customers_first_seen_2016,
    (SELECT COUNT(DISTINCT customer_unique_id) FROM #Ret)                AS customers_who_returned,
    (SELECT SUM(order_gmv) FROM #O WHERE purchased_at >= '2017-01-01')   AS gmv_2017_to_aug_2018;


-- A. Cohort size and first-order profile
SELECT
    cohort,
    COUNT(*)                                                             AS customers,
    CAST(AVG(first_gmv) AS DECIMAL(10,2))                                AS avg_first_order_gmv,
    CAST(100.0 * SUM(CASE WHEN first_late = 1 THEN 1 ELSE 0 END)
         / NULLIF(COUNT(first_late), 0) AS DECIMAL(5,1))                 AS pct_first_order_late
FROM #Cust
GROUP BY cohort
ORDER BY cohort;


-- B. Retention matrix: % of cohort with a return order in month k (k = 1..12).
--    NULL = month k is not fully inside the data yet (not the same as 0).
WITH Active AS
(
    SELECT DISTINCT cohort, customer_unique_id, month_k FROM #Ret WHERE month_k BETWEEN 0 AND 12
),
Size AS
(
    SELECT cohort, COUNT(*) AS customers FROM #Cust GROUP BY cohort
),
Cell AS
(
    SELECT S.cohort, S.customers, K.k,
           CASE WHEN DATEADD(MONTH, K.k, S.cohort) <= '2018-08-01' THEN
                CAST(100.0 * (SELECT COUNT(*) FROM Active A WHERE A.cohort = S.cohort AND A.month_k = K.k)
                     / S.customers AS DECIMAL(5,2)) END AS pct
    FROM Size S
    CROSS JOIN (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) K(k)
)
SELECT
    cohort, customers,
    MAX(CASE WHEN k = 0  THEN pct END) AS m0_same_month,
    MAX(CASE WHEN k = 1  THEN pct END) AS m1,
    MAX(CASE WHEN k = 2  THEN pct END) AS m2,
    MAX(CASE WHEN k = 3  THEN pct END) AS m3,
    MAX(CASE WHEN k = 4  THEN pct END) AS m4,
    MAX(CASE WHEN k = 5  THEN pct END) AS m5,
    MAX(CASE WHEN k = 6  THEN pct END) AS m6,
    MAX(CASE WHEN k = 9  THEN pct END) AS m9,
    MAX(CASE WHEN k = 12 THEN pct END) AS m12
FROM Cell
GROUP BY cohort, customers
ORDER BY cohort;


-- C. Fair return rates per cohort: came back within 90 / 180 days
--    (90 days: cohorts up to May 2018; 180 days: cohorts up to Feb 2018)
WITH R AS
(
    SELECT customer_unique_id,
           MAX(CASE WHEN days_after <=  90 THEN 1 ELSE 0 END) AS back_90,
           MAX(CASE WHEN days_after <= 180 THEN 1 ELSE 0 END) AS back_180
    FROM #Ret GROUP BY customer_unique_id
)
SELECT
    C.cohort,
    COUNT(*)                                                                         AS customers,
    CAST(100.0 * SUM(CASE WHEN C.first_late = 1 THEN 1 ELSE 0 END)
         / NULLIF(COUNT(C.first_late), 0) AS DECIMAL(5,1))                           AS pct_first_order_late,
    CASE WHEN C.cohort <= '2018-05-01' THEN
         CAST(100.0 * SUM(ISNULL(R.back_90, 0))  / COUNT(*) AS DECIMAL(5,2)) END      AS pct_back_within_90d,
    CASE WHEN C.cohort <= '2018-02-01' THEN
         CAST(100.0 * SUM(ISNULL(R.back_180, 0)) / COUNT(*) AS DECIMAL(5,2)) END      AS pct_back_within_180d
FROM #Cust C
LEFT JOIN R ON R.customer_unique_id = C.customer_unique_id
GROUP BY C.cohort
ORDER BY C.cohort;

-- C2. Same 90-day return, split by the first order: late vs on time
--     (cohorts Jan 2017 - May 2018, all together)
WITH R AS
(
    SELECT customer_unique_id, MAX(CASE WHEN days_after <= 90 THEN 1 ELSE 0 END) AS back_90
    FROM #Ret GROUP BY customer_unique_id
)
SELECT
    CASE C.first_late WHEN 1 THEN 'First order late' WHEN 0 THEN 'First order on time'
         ELSE 'First order not delivered' END                                         AS first_order,
    COUNT(*)                                                                          AS customers,
    CAST(100.0 * SUM(ISNULL(R.back_90, 0)) / COUNT(*) AS DECIMAL(5,2))                AS pct_back_within_90d
FROM #Cust C
LEFT JOIN R ON R.customer_unique_id = C.customer_unique_id
WHERE C.cohort <= '2018-05-01'
GROUP BY CASE C.first_late WHEN 1 THEN 'First order late' WHEN 0 THEN 'First order on time'
              ELSE 'First order not delivered' END;


-- D. Average retention curve (weighted over all cohorts that can see month k)
--    (active customers are counted per cohort and month first; SQL Server
--     does not allow a subquery inside SUM)
WITH ActiveCount AS
(
    SELECT cohort, month_k, COUNT(DISTINCT customer_unique_id) AS active
    FROM #Ret WHERE month_k BETWEEN 1 AND 12
    GROUP BY cohort, month_k
),
Size AS
(
    SELECT cohort, COUNT(*) AS customers FROM #Cust GROUP BY cohort
)
SELECT
    K.k                                                                              AS month_k,
    COUNT(DISTINCT S.cohort)                                                         AS cohorts_observed,
    SUM(S.customers)                                                                 AS customers_observed,
    CAST(100.0 * SUM(ISNULL(A.active, 0)) / SUM(S.customers) AS DECIMAL(5,2))        AS pct_active
FROM (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12)) K(k)
JOIN Size S ON DATEADD(MONTH, K.k, S.cohort) <= '2018-08-01'
LEFT JOIN ActiveCount A ON A.cohort = S.cohort AND A.month_k = K.k
GROUP BY K.k
ORDER BY K.k;


-- E. Revenue retention: GMV from returns within 180 days, per cohort customer
--    (cohorts Jan 2017 - Feb 2018, which all had 180 days)
WITH RG AS
(
    SELECT cohort, SUM(order_gmv) AS return_gmv FROM #Ret WHERE days_after <= 180 GROUP BY cohort
)
SELECT
    C.cohort,
    COUNT(*)                                                                         AS customers,
    SUM(C.first_gmv)                                                                 AS first_order_gmv,
    ISNULL(MAX(RG.return_gmv), 0)                                                    AS return_gmv_180d,
    CAST(100.0 * ISNULL(MAX(RG.return_gmv), 0) / SUM(C.first_gmv) AS DECIMAL(5,2))  AS return_gmv_pct_of_first,
    CAST(ISNULL(MAX(RG.return_gmv), 0) / COUNT(*) AS DECIMAL(8,2))                  AS return_gmv_per_customer
FROM #Cust C
LEFT JOIN RG ON RG.cohort = C.cohort
WHERE C.cohort <= '2018-02-01'
GROUP BY C.cohort
ORDER BY C.cohort;


DROP TABLE #AllOrd;
DROP TABLE #Val;
DROP TABLE #O;
DROP TABLE #Cust;
DROP TABLE #Ret;
