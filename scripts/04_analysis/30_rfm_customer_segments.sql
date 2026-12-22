/*
==========================================================================
 File     : 04_analysis/30_rfm_customer_segments.sql
 Category : Analysis (Phase 5: WHO are our best customers, and do they
            come back?)
 Purpose  : RFM = Recency (how long since the last order), Frequency (how
            many orders), Monetary (how much money).
              P. Checks: totals must match Phase 3 (97,905 orders,
                 13,449,529.68 BRL); customer_id vs customer_unique_id.
              A. Frequency: customers by number of orders, repeat rate,
                 share of GMV from repeat customers.
              B. Recency and Monetary spread (percentiles).
              C. RFM segments: size, GMV share, averages, review score.
              D. Time between 1st and 2nd order (repeat customers).
              E. What goes with coming back? Repeat rate by the FIRST
                 order's experience: review score, late delivery,
                 category, order value.
 Customer : customers.customer_unique_id. customer_id is NEW for every
            order in this dataset, so it can't show repeat buying.
 Scope    : Same as Phase 3: orders not canceled/unavailable, purchased
            2017-01-01 to 2018-08-31.
 Money    : Monetary = Product GMV = SUM(price) as DECIMAL(12,2), freight
            excluded. Sales value, NOT profit.
 Recency  : Days from the last order to 2018-09-01 (the day after the
            window ends, used as "today").
 Scores   : R and M = NTILE(5) over all customers (5 = best: most recent /
            most money). F can't be split into 5 equal groups, because
            about 97% of customers ordered once, so F = number of orders.
            Segments are simple, explained rules (see section C).
 Fairness : A customer who first bought in August 2018 had only days to
            come back. Sections D and E use only customers whose first
            order was before 2018-03-01, so everyone had 6+ months.
 Caution  : Section E shows what GOES WITH coming back. It does not
            prove what causes it.
 When run : Read-only. Temporary tables are dropped at the end.
==========================================================================
*/

SET NOCOUNT ON;

-- One row per order in scope: customer, value, timing, experience
IF OBJECT_ID('tempdb..#Ord') IS NOT NULL DROP TABLE #Ord;
SELECT
    O.order_id,
    C.customer_unique_id,
    O.order_purchase_timestamp                                                 AS purchased_at,
    CASE WHEN O.order_delivered_customer_date IS NULL THEN NULL
         WHEN CAST(O.order_delivered_customer_date AS DATE) > O.order_estimated_delivery_date THEN 1
         ELSE 0 END                                                            AS is_late      -- NULL = not delivered
INTO #Ord
FROM orders O
JOIN customers C ON C.customer_id = O.customer_id
WHERE O.order_status NOT IN ('canceled', 'unavailable')
  AND O.order_purchase_timestamp >= '2017-01-01'
  AND O.order_purchase_timestamp <  '2018-09-01';

-- Order GMV and the order's main category (category of its most expensive item)
IF OBJECT_ID('tempdb..#ItemRank') IS NOT NULL DROP TABLE #ItemRank;
SELECT
    I.order_id,
    CAST(ROUND(I.price, 2) AS DECIMAL(12,2))                                  AS price,
    COALESCE(T.column2, P.product_category_name, 'unknown')                   AS category,
    ROW_NUMBER() OVER (PARTITION BY I.order_id ORDER BY I.price DESC, I.order_item_id) AS rn
INTO #ItemRank
FROM order_items I
JOIN #Ord X           ON X.order_id = I.order_id
LEFT JOIN products P  ON P.product_id = I.product_id
LEFT JOIN product_category_name_translation T ON T.column1 = P.product_category_name;

IF OBJECT_ID('tempdb..#OrdVal') IS NOT NULL DROP TABLE #OrdVal;
SELECT
    order_id,
    SUM(price)                                     AS order_gmv,
    MAX(CASE WHEN rn = 1 THEN category END)        AS main_category
INTO #OrdVal
FROM #ItemRank
GROUP BY order_id;

IF OBJECT_ID('tempdb..#Rev') IS NOT NULL DROP TABLE #Rev;
SELECT order_id, AVG(CAST(review_score AS DECIMAL(4,2))) AS review_score
INTO #Rev
FROM order_reviews
GROUP BY order_id;

-- Orders with value, review and the order's number for that customer
IF OBJECT_ID('tempdb..#O') IS NOT NULL DROP TABLE #O;
SELECT
    X.order_id, X.customer_unique_id, X.purchased_at, X.is_late,
    COALESCE(V.order_gmv, 0)                       AS order_gmv,
    V.main_category,
    R.review_score,
    ROW_NUMBER() OVER (PARTITION BY X.customer_unique_id ORDER BY X.purchased_at, X.order_id) AS order_no
INTO #O
FROM #Ord X
LEFT JOIN #OrdVal V ON V.order_id = X.order_id
LEFT JOIN #Rev R    ON R.order_id = X.order_id;

-- One row per customer
IF OBJECT_ID('tempdb..#Cust') IS NOT NULL DROP TABLE #Cust;
SELECT
    customer_unique_id,
    COUNT(*)                                                         AS orders,
    SUM(order_gmv)                                                   AS monetary,
    MIN(purchased_at)                                                AS first_purchase,
    MAX(purchased_at)                                                AS last_purchase,
    DATEDIFF(DAY, MAX(purchased_at), '2018-09-01')                   AS recency_days,
    MAX(CASE WHEN order_no = 2 THEN purchased_at END)                AS second_purchase,
    AVG(review_score)                                                AS avg_review
INTO #Cust
FROM #O
GROUP BY customer_unique_id;

-- Scores and segments
IF OBJECT_ID('tempdb..#RFM') IS NOT NULL DROP TABLE #RFM;
SELECT
    C.*,
    NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,   -- 5 = most recent
    NTILE(5) OVER (ORDER BY monetary ASC,      customer_unique_id) AS m_score    -- 5 = most money
INTO #RFM
FROM #Cust C;

ALTER TABLE #RFM ADD segment VARCHAR(40);
/*  Segment rules (in this order):
      Repeat customers (2+ orders):
        1. Champions            : bought again AND last order in the 2 most recent R groups
        2. Repeat, slipping     : bought again, but last order is older
      One-time customers:
        3. New big spenders     : recent (R 4-5) and high value (M 4-5)
        4. New, low/mid value   : recent (R 4-5), M 1-3
        5. Cooling              : R = 3 (middle)
        6. Lost big spenders    : old (R 1-2) and high value (M 4-5)
        7. Lost, low/mid value  : old (R 1-2), M 1-3                                    */
UPDATE #RFM SET segment =
    CASE WHEN orders >= 2 AND r_score >= 4 THEN '1. Champions (repeat, recent)'
         WHEN orders >= 2                  THEN '2. Repeat, slipping'
         WHEN r_score >= 4 AND m_score >= 4 THEN '3. New big spenders'
         WHEN r_score >= 4                 THEN '4. New, low/mid value'
         WHEN r_score  = 3                 THEN '5. Cooling'
         WHEN m_score >= 4                 THEN '6. Lost big spenders'
         ELSE                                   '7. Lost, low/mid value' END;


-- P. Checks
SELECT
    (SELECT COUNT(*) FROM #O)                                         AS orders,
    (SELECT SUM(order_gmv) FROM #O)                                   AS product_gmv,
    (SELECT COUNT(*) FROM #O WHERE main_category IS NULL)             AS orders_without_items,
    (SELECT COUNT(DISTINCT C.customer_id) FROM orders O JOIN customers C ON C.customer_id = O.customer_id
      WHERE O.order_id IN (SELECT order_id FROM #O))                  AS distinct_customer_id,
    (SELECT COUNT(*) FROM #Cust)                                      AS distinct_customer_unique_id;


-- A. Frequency: how many customers come back?
SELECT
    CASE WHEN orders >= 4 THEN '4+' ELSE CAST(orders AS VARCHAR(2)) END        AS orders_per_customer,
    COUNT(*)                                                                    AS customers,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,2))              AS pct_of_customers,
    SUM(monetary)                                                               AS product_gmv,
    CAST(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER () AS DECIMAL(5,2))    AS pct_of_gmv,
    CAST(AVG(monetary) AS DECIMAL(10,2))                                        AS avg_gmv_per_customer
FROM #Cust
GROUP BY CASE WHEN orders >= 4 THEN '4+' ELSE CAST(orders AS VARCHAR(2)) END
ORDER BY orders_per_customer;


-- B. Recency and Monetary spread
SELECT TOP 1
    CAST(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY recency_days) OVER () AS INT)        AS recency_p25,
    CAST(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY recency_days) OVER () AS INT)        AS recency_median,
    CAST(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY recency_days) OVER () AS INT)        AS recency_p75,
    CAST(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY monetary) OVER () AS DECIMAL(10,2))  AS monetary_p25,
    CAST(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY monetary) OVER () AS DECIMAL(10,2))  AS monetary_median,
    CAST(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY monetary) OVER () AS DECIMAL(10,2))  AS monetary_p75,
    CAST(PERCENTILE_CONT(0.90) WITHIN GROUP (ORDER BY monetary) OVER () AS DECIMAL(10,2))  AS monetary_p90,
    CAST(PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY monetary) OVER () AS DECIMAL(10,2))  AS monetary_p99,
    CAST(AVG(monetary) OVER () AS DECIMAL(10,2))                                           AS monetary_avg
FROM #Cust;

-- B2. Score boundaries: what each R and M group means in days and BRL
SELECT r_score AS score,
       MIN(recency_days) AS recency_min_days, MAX(recency_days) AS recency_max_days,
       NULL AS monetary_min, NULL AS monetary_max
FROM #RFM GROUP BY r_score
UNION ALL
SELECT m_score + 10, NULL, NULL, MIN(monetary), MAX(monetary)
FROM #RFM GROUP BY m_score
ORDER BY score;   -- 1-5 = R groups, 11-15 = M groups 1-5


-- C. RFM segments
SELECT
    segment,
    COUNT(*)                                                                    AS customers,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))              AS pct_of_customers,
    SUM(monetary)                                                               AS product_gmv,
    CAST(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER () AS DECIMAL(5,1))    AS pct_of_gmv,
    CAST(AVG(1.0 * orders) AS DECIMAL(4,2))                                     AS avg_orders,
    CAST(AVG(monetary) AS DECIMAL(10,2))                                        AS avg_gmv_per_customer,
    AVG(recency_days)                                                           AS avg_recency_days,
    CAST(AVG(avg_review) AS DECIMAL(4,2))                                       AS avg_review
FROM #RFM
GROUP BY segment
ORDER BY segment;


-- D. Time from 1st to 2nd order (first order before 2018-03-01, so everyone had 6+ months)
SELECT TOP 1
    COUNT(*) OVER ()                                                                         AS repeat_customers,
    CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DATEDIFF(DAY, first_purchase, second_purchase)) OVER () AS INT) AS median_days_to_2nd,
    CAST(100.0 * SUM(CASE WHEN DATEDIFF(DAY, first_purchase, second_purchase) = 0  THEN 1 ELSE 0 END) OVER () / COUNT(*) OVER () AS DECIMAL(5,1)) AS pct_same_day,
    CAST(100.0 * SUM(CASE WHEN DATEDIFF(DAY, first_purchase, second_purchase) <= 30 THEN 1 ELSE 0 END) OVER () / COUNT(*) OVER () AS DECIMAL(5,1)) AS pct_within_30_days,
    CAST(100.0 * SUM(CASE WHEN DATEDIFF(DAY, first_purchase, second_purchase) <= 90 THEN 1 ELSE 0 END) OVER () / COUNT(*) OVER () AS DECIMAL(5,1)) AS pct_within_90_days
FROM #Cust
WHERE first_purchase < '2018-03-01' AND second_purchase IS NOT NULL;

-- D2. Same-day "repeat" orders: real second visits, or one basket split into 2 orders?
SELECT
    CASE WHEN DATEDIFF(MINUTE, first_purchase, second_purchase) < 60 THEN 'Within 1 hour'
         WHEN DATEDIFF(DAY, first_purchase, second_purchase) = 0    THEN 'Same day, later'
         ELSE 'Another day' END                                      AS gap,
    COUNT(*)                                                         AS customers
FROM #Cust
WHERE second_purchase IS NOT NULL
GROUP BY CASE WHEN DATEDIFF(MINUTE, first_purchase, second_purchase) < 60 THEN 'Within 1 hour'
              WHEN DATEDIFF(DAY, first_purchase, second_purchase) = 0    THEN 'Same day, later'
              ELSE 'Another day' END;


-- E. What goes with coming back? Based on the FIRST order.
--    Repeat = a 2nd order on ANOTHER day (same-day 2nd orders are usually one shopping trip).
--    Only customers whose first order was before 2018-03-01 (6+ months to return).
IF OBJECT_ID('tempdb..#First') IS NOT NULL DROP TABLE #First;
SELECT
    O.customer_unique_id,
    O.review_score, O.is_late, O.main_category, O.order_gmv,
    CASE WHEN EXISTS (SELECT 1 FROM #O L
                      WHERE L.customer_unique_id = O.customer_unique_id
                        AND L.order_no > 1
                        AND CAST(L.purchased_at AS DATE) > CAST(O.purchased_at AS DATE))
         THEN 1 ELSE 0 END                                          AS came_back
INTO #First
FROM #O O
WHERE O.order_no = 1 AND O.purchased_at < '2018-03-01';

SELECT 'All (baseline)' AS factor, 'all' AS value, COUNT(*) AS customers,
       CAST(100.0 * SUM(came_back) / COUNT(*) AS DECIMAL(5,2)) AS pct_came_back
FROM #First
UNION ALL
SELECT 'First review', ISNULL(CAST(CAST(ROUND(review_score, 0) AS INT) AS VARCHAR(10)), 'no review'),
       COUNT(*), CAST(100.0 * SUM(came_back) / COUNT(*) AS DECIMAL(5,2))
FROM #First
GROUP BY ISNULL(CAST(CAST(ROUND(review_score, 0) AS INT) AS VARCHAR(10)), 'no review')
UNION ALL
SELECT 'First delivery', CASE is_late WHEN 1 THEN 'late' WHEN 0 THEN 'on time' ELSE 'not delivered' END,
       COUNT(*), CAST(100.0 * SUM(came_back) / COUNT(*) AS DECIMAL(5,2))
FROM #First
GROUP BY CASE is_late WHEN 1 THEN 'late' WHEN 0 THEN 'on time' ELSE 'not delivered' END
UNION ALL
SELECT 'First order value',
       CASE WHEN order_gmv < 50 THEN '1. under 50' WHEN order_gmv < 100 THEN '2. 50-99'
            WHEN order_gmv < 200 THEN '3. 100-199' ELSE '4. 200+' END,
       COUNT(*), CAST(100.0 * SUM(came_back) / COUNT(*) AS DECIMAL(5,2))
FROM #First
GROUP BY CASE WHEN order_gmv < 50 THEN '1. under 50' WHEN order_gmv < 100 THEN '2. 50-99'
              WHEN order_gmv < 200 THEN '3. 100-199' ELSE '4. 200+' END
ORDER BY factor, value;

-- E2. First-order category: highest and lowest return rates (categories with 1,000+ first orders)
SELECT
    main_category,
    COUNT(*)                                                         AS customers,
    CAST(100.0 * SUM(came_back) / COUNT(*) AS DECIMAL(5,2))          AS pct_came_back
FROM #First
GROUP BY main_category
HAVING COUNT(*) >= 1000
ORDER BY pct_came_back DESC;


DROP TABLE #Ord;
DROP TABLE #ItemRank;
DROP TABLE #OrdVal;
DROP TABLE #Rev;
DROP TABLE #O;
DROP TABLE #Cust;
DROP TABLE #RFM;
DROP TABLE #First;
