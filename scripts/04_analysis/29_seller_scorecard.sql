/*
==========================================================================
 File     : 04_analysis/29_seller_scorecard.sql
 Category : Analysis (Phase 4, step 2: WHICH SELLERS cause the problems?)
 Purpose  : One scorecard row per seller, then use it to answer:
              P. Checks (sellers, order-seller pairs, multi-seller orders).
              A. How concentrated are sales across sellers?
              B. Seller tiers (Good / Watch / Problem): their share of
                 sales vs their share of late orders and bad reviews.
              C. Scorecard of the 15 biggest sellers.
              D. The 15 worst sellers (30+ orders) by % negative reviews.
              E. Are late orders concentrated in a few sellers?
              F. Sensitivity check: do multi-seller orders change the
                 tier results? (F1 counts them; F2 redoes the tier table
                 with single-seller orders only.)
              G. Why do multi-seller orders get so many bad reviews?
                 Share of negative review texts that mention a missing
                 part of the order (rough keyword check, split shipments).
 Scope    : DELIVERED orders with a delivery date, purchased 2017-01-01
            to 2018-08-31 (same base as file 28: 96,203 orders).
 Units    : One row per ORDER-SELLER pair (97,541 pairs from 96,203
            orders). An order with 2 sellers counts once for EACH seller:
              - each seller gets only its OWN items' GMV (no double GMV);
              - BOTH sellers get the order's lateness and review score,
                because the data says the ORDER was late / reviewed, not
                which seller's items caused it or which seller the
                customer criticised.
            So a multi-seller order is ONE customer order, not two. Shares
            in B and E ("% of late orders", "% of negative reviews") are
            shares of order-seller PAIRS, and a late 2-seller order is in
            them twice. Section F shows how much this matters.
 Rules    : Late = delivery date after estimated date (as file 28).
            Missed deadline = handed to carrier after that seller's latest
            shipping_limit_date in the order.
            Tiers use only sellers with 30+ delivered orders (smaller
            sellers' rates are too noisy) and are a starting rule, not a
            fixed policy:
              Problem = late >= 15%  OR avg review < 3.8
              Watch   = late >= 10%  OR avg review < 4.0  (if not Problem)
              Good    = everything else
            Seller IDs are long hashes; only the first 8 characters are
            shown, which is enough to tell them apart here.
 When run : Read-only. Temporary tables are dropped at the end.
==========================================================================
*/

SET NOCOUNT ON;

-- Delivered orders in the window with lateness and review score
IF OBJECT_ID('tempdb..#O') IS NOT NULL DROP TABLE #O;
SELECT
    O.order_id,
    O.order_delivered_carrier_date,
    CASE WHEN CAST(O.order_delivered_customer_date AS DATE) > O.order_estimated_delivery_date THEN 1 ELSE 0 END AS is_late,
    R.review_score
INTO #O
FROM orders O
LEFT JOIN (SELECT order_id, AVG(CAST(review_score AS DECIMAL(4,2))) AS review_score
           FROM order_reviews GROUP BY order_id) R ON R.order_id = O.order_id
WHERE O.order_status = 'delivered'
  AND O.order_delivered_customer_date IS NOT NULL
  AND O.order_purchase_timestamp >= '2017-01-01'
  AND O.order_purchase_timestamp <  '2018-09-01';

-- One row per order-seller pair
IF OBJECT_ID('tempdb..#OS') IS NOT NULL DROP TABLE #OS;
SELECT
    I.seller_id,
    I.order_id,
    SUM(CAST(ROUND(I.price, 2) AS DECIMAL(12,2)))  AS seller_gmv,
    MAX(I.shipping_limit_date)                     AS shipping_limit_date
INTO #OS
FROM order_items I
JOIN #O ON #O.order_id = I.order_id
GROUP BY I.seller_id, I.order_id;

-- The scorecard: one row per seller
IF OBJECT_ID('tempdb..#Card') IS NOT NULL DROP TABLE #Card;
SELECT
    X.seller_id,
    S.seller_state,
    COUNT(*)                                                                      AS orders,
    SUM(X.seller_gmv)                                                             AS gmv,
    SUM(O.is_late)                                                                AS late_orders,
    100.0 * SUM(O.is_late) / COUNT(*)                                             AS pct_late,
    100.0 * SUM(CASE WHEN O.order_delivered_carrier_date > X.shipping_limit_date THEN 1 ELSE 0 END) / COUNT(*) AS pct_missed_deadline,
    AVG(O.review_score)                                                           AS avg_review,
    SUM(CASE WHEN O.review_score <= 2 THEN 1 ELSE 0 END)                          AS negative_orders,
    100.0 * SUM(CASE WHEN O.review_score <= 2 THEN 1 ELSE 0 END) / NULLIF(COUNT(O.review_score), 0) AS pct_negative,
    CAST(NULL AS VARCHAR(25))                                                     AS tier
INTO #Card
FROM #OS X
JOIN #O O      ON O.order_id  = X.order_id
JOIN sellers S ON S.seller_id = X.seller_id
GROUP BY X.seller_id, S.seller_state;

UPDATE #Card SET tier =
    CASE WHEN orders < 30                          THEN '4. Small (<30 orders)'
         WHEN pct_late >= 15 OR avg_review < 3.8   THEN '3. Problem'
         WHEN pct_late >= 10 OR avg_review < 4.0   THEN '2. Watch'
         ELSE                                           '1. Good' END;


-- P. Checks
SELECT
    (SELECT COUNT(*) FROM #O)                                                  AS delivered_orders,
    (SELECT COUNT(*) FROM #OS)                                                 AS order_seller_pairs,
    (SELECT COUNT(*) FROM (SELECT order_id FROM #OS GROUP BY order_id HAVING COUNT(*) > 1) M) AS multi_seller_orders,
    (SELECT COUNT(*) FROM #Card)                                               AS sellers,
    (SELECT SUM(gmv) FROM #Card)                                               AS total_seller_gmv;


-- A. Sales concentration across sellers
WITH R AS
(
    SELECT gmv, orders,
           ROW_NUMBER() OVER (ORDER BY gmv DESC) AS rn,
           COUNT(*)     OVER ()                  AS n
    FROM #Card
)
SELECT
    MAX(n)                                                                              AS sellers,
    SUM(CASE WHEN orders >= 30 THEN 1 ELSE 0 END)                                       AS sellers_30plus_orders,
    SUM(CASE WHEN orders <  10 THEN 1 ELSE 0 END)                                       AS sellers_under_10_orders,
    CAST(100.0 * SUM(CASE WHEN rn <= 0.01 * n THEN gmv ELSE 0 END) / SUM(gmv) AS DECIMAL(5,1)) AS top1pct_sellers_gmv_share,
    CAST(100.0 * SUM(CASE WHEN rn <= 0.10 * n THEN gmv ELSE 0 END) / SUM(gmv) AS DECIMAL(5,1)) AS top10pct_sellers_gmv_share,
    CAST(100.0 * SUM(CASE WHEN rn <= 0.20 * n THEN gmv ELSE 0 END) / SUM(gmv) AS DECIMAL(5,1)) AS top20pct_sellers_gmv_share
FROM R;


-- B. Seller tiers: share of sellers, sales, late orders and bad reviews
SELECT
    tier,
    COUNT(*)                                                                    AS sellers,
    SUM(orders)                                                                 AS order_seller_pairs,
    CAST(100.0 * SUM(gmv)             / SUM(SUM(gmv))             OVER () AS DECIMAL(5,1)) AS pct_of_gmv,
    CAST(100.0 * SUM(orders)          / SUM(SUM(orders))          OVER () AS DECIMAL(5,1)) AS pct_of_orders,
    CAST(100.0 * SUM(late_orders)     / SUM(SUM(late_orders))     OVER () AS DECIMAL(5,1)) AS pct_of_late_orders,
    CAST(100.0 * SUM(negative_orders) / SUM(SUM(negative_orders)) OVER () AS DECIMAL(5,1)) AS pct_of_negative_reviews,
    CAST(100.0 * SUM(late_orders) / SUM(orders) AS DECIMAL(5,1))                AS tier_pct_late,
    CAST(100.0 * SUM(negative_orders) / SUM(orders) AS DECIMAL(5,1))            AS tier_pct_negative_approx
FROM #Card
GROUP BY tier
ORDER BY tier;


-- C. The 15 biggest sellers by GMV
SELECT TOP 15
    LEFT(seller_id, 8)                          AS seller,
    seller_state,
    orders,
    gmv,
    CAST(100.0 * gmv / SUM(gmv) OVER () AS DECIMAL(5,2)) AS pct_of_gmv,
    CAST(pct_late AS DECIMAL(5,1))              AS pct_late,
    CAST(pct_missed_deadline AS DECIMAL(5,1))   AS pct_missed_deadline,
    CAST(avg_review AS DECIMAL(4,2))            AS avg_review,
    CAST(pct_negative AS DECIMAL(5,1))          AS pct_negative,
    tier
FROM #Card
ORDER BY gmv DESC;


-- D. The 15 worst sellers with 30+ orders, by % negative reviews
SELECT TOP 15
    LEFT(seller_id, 8)                          AS seller,
    seller_state,
    orders,
    gmv,
    CAST(pct_late AS DECIMAL(5,1))              AS pct_late,
    CAST(pct_missed_deadline AS DECIMAL(5,1))   AS pct_missed_deadline,
    CAST(avg_review AS DECIMAL(4,2))            AS avg_review,
    CAST(pct_negative AS DECIMAL(5,1))          AS pct_negative
FROM #Card
WHERE orders >= 30
ORDER BY pct_negative DESC;


-- E. Are late orders concentrated? Sellers ranked by number of late orders
WITH R AS
(
    SELECT late_orders, orders,
           ROW_NUMBER() OVER (ORDER BY late_orders DESC, orders) AS rn
    FROM #Card
)
SELECT
    band,
    MAX(rn)                                                                               AS sellers_up_to,
    CAST(100.0 * SUM(late_orders) / (SELECT SUM(late_orders) FROM #Card) AS DECIMAL(5,1)) AS pct_of_late_orders,
    CAST(100.0 * SUM(orders)      / (SELECT SUM(orders)      FROM #Card) AS DECIMAL(5,1)) AS pct_of_orders
FROM (SELECT *, CASE WHEN rn <= 50 THEN 'Top 50 sellers by late orders'
                     WHEN rn <= 200 THEN 'Next 150'
                     ELSE 'All other sellers' END AS band
      FROM R) T
GROUP BY band
ORDER BY MAX(rn);


-- F1. Multi-seller orders: how many, and how many of them are late / negative?
WITH M AS
(
    SELECT order_id, COUNT(*) AS sellers FROM #OS GROUP BY order_id
)
SELECT
    CASE WHEN M.sellers = 1 THEN '1 seller' ELSE '2+ sellers' END              AS order_type,
    COUNT(*)                                                                    AS orders,
    SUM(M.sellers)                                                              AS order_seller_pairs,
    SUM(O.is_late)                                                              AS late_orders,
    CAST(100.0 * SUM(O.is_late) / COUNT(*) AS DECIMAL(5,1))                     AS pct_late,
    SUM(CASE WHEN O.review_score <= 2 THEN 1 ELSE 0 END)                        AS negative_orders,
    CAST(100.0 * SUM(CASE WHEN O.review_score <= 2 THEN 1 ELSE 0 END)
         / NULLIF(COUNT(O.review_score), 0) AS DECIMAL(5,1))                    AS pct_negative
FROM M
JOIN #O O ON O.order_id = M.order_id
GROUP BY CASE WHEN M.sellers = 1 THEN '1 seller' ELSE '2+ sellers' END;

-- F2. Tier table again, using ONLY single-seller orders (every order counted once).
--     Tiers stay as assigned in #Card; only the shares are recounted.
WITH Single AS
(
    SELECT order_id FROM #OS GROUP BY order_id HAVING COUNT(*) = 1
)
SELECT
    C.tier,
    COUNT(*)                                                                         AS orders,
    CAST(100.0 * SUM(X.seller_gmv) / SUM(SUM(X.seller_gmv)) OVER () AS DECIMAL(5,1)) AS pct_of_gmv,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))                   AS pct_of_orders,
    CAST(100.0 * SUM(O.is_late) / SUM(SUM(O.is_late)) OVER () AS DECIMAL(5,1))       AS pct_of_late_orders,
    CAST(100.0 * SUM(CASE WHEN O.review_score <= 2 THEN 1 ELSE 0 END)
         / SUM(SUM(CASE WHEN O.review_score <= 2 THEN 1 ELSE 0 END)) OVER () AS DECIMAL(5,1)) AS pct_of_negative_reviews
FROM #OS X
JOIN Single S  ON S.order_id  = X.order_id
JOIN #O O      ON O.order_id  = X.order_id
JOIN #Card C   ON C.seller_id = X.seller_id
GROUP BY C.tier
ORDER BY C.tier;


-- G. Negative reviews (one row per REVIEW) of 1-seller vs 2+ seller orders:
--    how many texts mention a missing part? Rough keyword list, not the
--    Phase 2 classifier; read it as a signal, not an exact count.
WITH Sellers AS
(
    SELECT order_id, COUNT(*) AS sellers FROM #OS GROUP BY order_id
),
N AS
(
    SELECT CASE WHEN S.sellers > 1 THEN '2+ sellers' ELSE '1 seller' END AS order_type,
           LOWER(R.review_comment_message)                                AS msg
    FROM order_reviews R
    JOIN Sellers S ON S.order_id = R.order_id
    WHERE R.review_score <= 2
),
F AS
(
    SELECT order_type,
           CASE WHEN msg IS NOT NULL AND LTRIM(msg) <> '' THEN 1 ELSE 0 END AS has_text,
           CASE WHEN msg LIKE '%falt%'          OR msg LIKE '%recebi apenas%' OR msg LIKE '%só recebi%'
                  OR msg LIKE '%so recebi%'     OR msg LIKE '%recebi somente%' OR msg LIKE '%recebi só%'
                  OR msg LIKE '%recebi so %'    OR msg LIKE '%um dos%'        OR msg LIKE '%uma das%'
                  OR msg LIKE '%não recebi o%'  OR msg LIKE '%nao recebi o%'
                  OR msg LIKE '%não chegou o%'  OR msg LIKE '%nao chegou o%'  THEN 1 ELSE 0 END AS mentions_missing_part
    FROM N
)
SELECT
    order_type,
    COUNT(*)                                                                   AS negative_reviews,
    SUM(has_text)                                                              AS with_text,
    SUM(mentions_missing_part)                                                 AS mentions_missing_part,
    CAST(100.0 * SUM(mentions_missing_part) / NULLIF(SUM(has_text), 0) AS DECIMAL(5,1)) AS pct_of_text_reviews
FROM F
GROUP BY order_type;


DROP TABLE #O;
DROP TABLE #OS;
DROP TABLE #Card;
