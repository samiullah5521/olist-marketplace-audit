/*
==========================================================================
 File     : 04_analysis/28_delivery_performance_and_review_impact.sql
 Category : Analysis (Phase 4, step 1: IS DELIVERY HURTING US?)
 Purpose  : Measure how fast and how reliable delivery is, where it fails,
            and how lateness relates to review scores.
              P. Data checks (missing / impossible dates, late definitions).
              A. Overall: delivery days, promised days, % late.
              B. Stages: approval, seller handling, carrier transport;
                 % of orders the seller handed over after the deadline.
              C. Monthly trend of % late and median delivery days.
              D. Customer states: speed, % late, review score, freight.
              E. Lateness vs review score (delay buckets).
              F. On-time orders only: does FASTER delivery still help?
              G. Same-state vs cross-state shipping (single-seller orders).
 Scope    : Orders purchased 2017-01-01 to 2018-08-31 (same window as
            Phase 3). Delivery metrics use DELIVERED orders that have a
            customer delivery date.
 Late     : Late = delivery DATE after the estimated delivery DATE.
            The estimate is stored as a date at 00:00, so comparing full
            timestamps (as Phase 2 did) counts a delivery on the promised
            day itself as late. Section P shows both counts.
 Reviews  : Some orders have more than one review; the order's review
            score = average of its reviews. Negative = average <= 2.
 Caution  : Lateness and low scores moving together is a correlation;
            it does not by itself prove lateness causes the low score.
 When run : Read-only. Temporary tables are dropped at the end.
==========================================================================
*/

SET NOCOUNT ON;

-- One row per order in the window, with delivery timings
IF OBJECT_ID('tempdb..#Del') IS NOT NULL DROP TABLE #Del;

SELECT
    O.order_id,
    O.order_status,
    C.customer_state,
    O.order_purchase_timestamp                                    AS purchased_at,
    DATEFROMPARTS(YEAR(O.order_purchase_timestamp), MONTH(O.order_purchase_timestamp), 1) AS purchase_month,
    O.order_approved_at,
    O.order_delivered_carrier_date,
    O.order_delivered_customer_date,
    O.order_estimated_delivery_date,
    DATEDIFF(HOUR, O.order_purchase_timestamp, O.order_delivered_customer_date) / 24.0 AS delivery_days,
    DATEDIFF(DAY,  CAST(O.order_purchase_timestamp AS DATE), O.order_estimated_delivery_date) AS promised_days,
    DATEDIFF(DAY,  O.order_estimated_delivery_date, CAST(O.order_delivered_customer_date AS DATE)) AS days_vs_estimate, -- >0 late, <0 early
    CASE WHEN CAST(O.order_delivered_customer_date AS DATE) > O.order_estimated_delivery_date THEN 1 ELSE 0 END AS is_late,
    CASE WHEN O.order_delivered_customer_date > O.order_estimated_delivery_date THEN 1 ELSE 0 END AS is_late_timestamp_rule
INTO #Del
FROM orders O
JOIN customers C ON C.customer_id = O.customer_id
WHERE O.order_purchase_timestamp >= '2017-01-01'
  AND O.order_purchase_timestamp <  '2018-09-01';

-- Order-level extras: review score, seller deadline, freight, GMV, sellers
IF OBJECT_ID('tempdb..#Rev') IS NOT NULL DROP TABLE #Rev;
SELECT order_id, AVG(CAST(review_score AS DECIMAL(4,2))) AS review_score
INTO #Rev
FROM order_reviews
GROUP BY order_id;

IF OBJECT_ID('tempdb..#ItemAgg') IS NOT NULL DROP TABLE #ItemAgg;
SELECT
    I.order_id,
    MAX(I.shipping_limit_date)                              AS shipping_limit_date,
    SUM(CAST(ROUND(I.price, 2) AS DECIMAL(12,2)))           AS product_gmv,
    SUM(CAST(ROUND(I.freight_value, 2) AS DECIMAL(12,2)))   AS freight,
    COUNT(DISTINCT I.seller_id)                             AS sellers,
    MAX(S.seller_state)                                     AS seller_state   -- only used when sellers = 1
INTO #ItemAgg
FROM order_items I
JOIN sellers S ON S.seller_id = I.seller_id
GROUP BY I.order_id;

-- Delivered orders with a delivery date (the base for most sections)
IF OBJECT_ID('tempdb..#D') IS NOT NULL DROP TABLE #D;
SELECT D.*, R.review_score, A.shipping_limit_date, A.product_gmv, A.freight, A.sellers, A.seller_state
INTO #D
FROM #Del D
LEFT JOIN #Rev R     ON R.order_id = D.order_id
LEFT JOIN #ItemAgg A ON A.order_id = D.order_id
WHERE D.order_status = 'delivered'
  AND D.order_delivered_customer_date IS NOT NULL;


-- P. Data checks
SELECT
    (SELECT COUNT(*) FROM #Del)                                                        AS orders_in_window,
    (SELECT COUNT(*) FROM #Del WHERE order_status = 'delivered')                       AS delivered_status,
    (SELECT COUNT(*) FROM #Del WHERE order_status = 'delivered' AND order_delivered_customer_date IS NULL) AS delivered_but_no_date,
    (SELECT COUNT(*) FROM #Del WHERE order_status <> 'delivered' AND order_delivered_customer_date IS NOT NULL) AS not_delivered_status_but_date,
    (SELECT COUNT(*) FROM #D)                                                          AS delivered_base,
    (SELECT COUNT(*) FROM #D WHERE delivery_days < 0)                                  AS delivered_before_purchase,
    (SELECT COUNT(*) FROM #D WHERE order_delivered_carrier_date < purchased_at)        AS carrier_before_purchase,
    (SELECT COUNT(*) FROM #D WHERE order_delivered_carrier_date IS NULL)               AS no_carrier_date,
    (SELECT COUNT(*) FROM #D WHERE order_approved_at IS NULL)                          AS no_approval_date,
    (SELECT COUNT(*) FROM #D WHERE review_score IS NULL)                               AS no_review,
    (SELECT SUM(is_late) FROM #D)                                                      AS late_date_rule,
    (SELECT SUM(is_late_timestamp_rule) FROM #D)                                       AS late_timestamp_rule;


-- A. Overall delivery performance
SELECT TOP 1
    COUNT(*) OVER ()                                                                   AS delivered_orders,
    CAST(AVG(delivery_days) OVER () AS DECIMAL(6,1))                                   AS avg_delivery_days,
    CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days) OVER () AS DECIMAL(6,1)) AS median_delivery_days,
    CAST(PERCENTILE_CONT(0.9) WITHIN GROUP (ORDER BY delivery_days) OVER () AS DECIMAL(6,1)) AS p90_delivery_days,
    CAST(AVG(1.0 * promised_days) OVER () AS DECIMAL(6,1))                             AS avg_promised_days,
    CAST(100.0 * SUM(is_late) OVER () / COUNT(*) OVER () AS DECIMAL(5,1))              AS pct_late,
    CAST(AVG(CASE WHEN is_late = 0 THEN -1.0 * days_vs_estimate END) OVER () AS DECIMAL(6,1)) AS on_time_avg_days_early,
    CAST(AVG(CASE WHEN is_late = 1 THEN 1.0 * days_vs_estimate END) OVER () AS DECIMAL(6,1))  AS late_avg_days_late
FROM #D;


-- B. Where does the time go? Stage medians + seller deadline check
SELECT TOP 1
    CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DATEDIFF(MINUTE, purchased_at, order_approved_at) / 60.0) OVER () AS DECIMAL(6,1)) AS median_hours_to_approve,
    CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DATEDIFF(HOUR, order_approved_at, order_delivered_carrier_date) / 24.0) OVER () AS DECIMAL(6,1)) AS median_days_seller_handling,
    CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DATEDIFF(HOUR, order_delivered_carrier_date, order_delivered_customer_date) / 24.0) OVER () AS DECIMAL(6,1)) AS median_days_carrier_transport,
    CAST(AVG(DATEDIFF(HOUR, order_approved_at, order_delivered_carrier_date) / 24.0) OVER () AS DECIMAL(6,1)) AS avg_days_seller_handling,
    CAST(AVG(DATEDIFF(HOUR, order_delivered_carrier_date, order_delivered_customer_date) / 24.0) OVER () AS DECIMAL(6,1)) AS avg_days_carrier_transport
FROM #D
WHERE order_approved_at IS NOT NULL AND order_delivered_carrier_date IS NOT NULL
  AND order_delivered_carrier_date >= purchased_at;

-- B2. Seller missed the hand-over deadline: how often, and how late are those orders?
SELECT
    CASE WHEN order_delivered_carrier_date > shipping_limit_date THEN 'Seller missed deadline'
         ELSE 'Seller on time' END                                          AS seller_handover,
    COUNT(*)                                                                AS orders,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))          AS pct_of_orders,
    CAST(100.0 * SUM(is_late) / COUNT(*) AS DECIMAL(5,1))                   AS pct_late,
    SUM(is_late)                                                            AS late_orders,
    CAST(100.0 * SUM(is_late) / SUM(SUM(is_late)) OVER () AS DECIMAL(5,1))  AS pct_of_all_late
FROM #D
WHERE order_delivered_carrier_date IS NOT NULL AND shipping_limit_date IS NOT NULL
GROUP BY CASE WHEN order_delivered_carrier_date > shipping_limit_date THEN 'Seller missed deadline'
              ELSE 'Seller on time' END;


-- C. Monthly trend (by purchase month)
SELECT DISTINCT
    purchase_month,
    COUNT(*) OVER (PARTITION BY purchase_month)                                         AS delivered_orders,
    CAST(100.0 * SUM(is_late) OVER (PARTITION BY purchase_month)
         / COUNT(*) OVER (PARTITION BY purchase_month) AS DECIMAL(5,1))                 AS pct_late,
    CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY delivery_days)
         OVER (PARTITION BY purchase_month) AS DECIMAL(6,1))                            AS median_delivery_days,
    CAST(AVG(1.0 * promised_days) OVER (PARTITION BY purchase_month) AS DECIMAL(6,1))   AS avg_promised_days,
    CAST(AVG(review_score) OVER (PARTITION BY purchase_month) AS DECIMAL(4,2))          AS avg_review
FROM #D
ORDER BY purchase_month;


-- D. Customer states (states with 300+ delivered orders shown; rest summarised as 'Other')
WITH S AS
(
    SELECT
        customer_state,
        COUNT(*)                                                        AS orders,
        AVG(delivery_days)                                              AS avg_days,
        AVG(1.0 * promised_days)                                        AS avg_promised,
        100.0 * SUM(is_late) / COUNT(*)                                 AS pct_late,
        AVG(review_score)                                               AS avg_review,
        100.0 * SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END)
              / NULLIF(COUNT(review_score), 0)                          AS pct_negative,
        SUM(freight)                                                    AS freight,
        SUM(product_gmv)                                                AS gmv,
        100.0 * SUM(CASE WHEN product_gmv < 50 THEN 1 ELSE 0 END) / COUNT(*) AS pct_orders_under_50
    FROM #D
    GROUP BY customer_state
)
SELECT
    customer_state, orders,
    CAST(avg_days AS DECIMAL(6,1))                  AS avg_delivery_days,
    CAST(avg_promised AS DECIMAL(6,1))              AS avg_promised_days,
    CAST(pct_late AS DECIMAL(5,1))                  AS pct_late,
    CAST(avg_review AS DECIMAL(4,2))                AS avg_review,
    CAST(pct_negative AS DECIMAL(5,1))              AS pct_negative,
    CAST(freight / orders AS DECIMAL(8,2))          AS avg_freight_per_order,
    CAST(100.0 * freight / gmv AS DECIMAL(5,1))     AS freight_pct_of_gmv,
    CAST(pct_orders_under_50 AS DECIMAL(5,1))       AS pct_orders_under_50
FROM S
ORDER BY pct_late DESC;


-- E. Lateness vs review score
WITH B AS
(
    SELECT
        CASE
            WHEN days_vs_estimate <= -15 THEN '1. 15+ days early'
            WHEN days_vs_estimate <= -8  THEN '2. 8-14 days early'
            WHEN days_vs_estimate <= -1  THEN '3. 1-7 days early'
            WHEN days_vs_estimate =   0  THEN '4. On the promised day'
            WHEN days_vs_estimate <=  3  THEN '5. 1-3 days late'
            WHEN days_vs_estimate <=  7  THEN '6. 4-7 days late'
            WHEN days_vs_estimate <= 14  THEN '7. 8-14 days late'
            ELSE                              '8. 15+ days late'
        END AS delay_bucket,
        review_score
    FROM #D
    WHERE review_score IS NOT NULL
    UNION ALL
    -- Orders in the window that never arrived (not canceled/unavailable, no delivery date)
    SELECT '9. Never delivered (not canceled)', R.review_score
    FROM #Del X
    JOIN #Rev R ON R.order_id = X.order_id
    WHERE X.order_delivered_customer_date IS NULL
      AND X.order_status NOT IN ('canceled', 'unavailable')
)
SELECT
    delay_bucket,
    COUNT(*)                                                                    AS reviewed_orders,
    CAST(AVG(review_score) AS DECIMAL(4,2))                                     AS avg_review,
    CAST(100.0 * SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct_negative,
    CAST(100.0 * SUM(CASE WHEN review_score = 5 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1))  AS pct_five_star
FROM B
GROUP BY delay_bucket
ORDER BY delay_bucket;

-- E2. Share of all negative reviews that come from late or undelivered orders
WITH N AS
(
    SELECT CASE WHEN is_late = 1 THEN 'Delivered late' ELSE 'Delivered on time' END AS grp, review_score
    FROM #D WHERE review_score IS NOT NULL
    UNION ALL
    SELECT 'Never delivered (not canceled)', R.review_score
    FROM #Del X JOIN #Rev R ON R.order_id = X.order_id
    WHERE X.order_delivered_customer_date IS NULL AND X.order_status NOT IN ('canceled', 'unavailable')
)
SELECT
    grp,
    COUNT(*)                                                                    AS reviewed_orders,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))              AS pct_of_orders,
    SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END)                          AS negative_orders,
    CAST(100.0 * SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END)
         / SUM(SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END)) OVER () AS DECIMAL(5,1)) AS pct_of_all_negative
FROM N
GROUP BY grp
ORDER BY grp;


-- F. On-time orders only: does faster delivery still lift the score?
SELECT
    CASE
        WHEN delivery_days <  3  THEN '1. under 3 days'
        WHEN delivery_days <  7  THEN '2. 3-6 days'
        WHEN delivery_days < 14  THEN '3. 7-13 days'
        WHEN delivery_days < 21  THEN '4. 14-20 days'
        ELSE                          '5. 21+ days'
    END                                                                         AS delivery_speed,
    COUNT(*)                                                                    AS reviewed_orders,
    CAST(AVG(review_score) AS DECIMAL(4,2))                                     AS avg_review,
    CAST(100.0 * SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct_negative
FROM #D
WHERE is_late = 0 AND review_score IS NOT NULL
GROUP BY CASE
        WHEN delivery_days <  3  THEN '1. under 3 days'
        WHEN delivery_days <  7  THEN '2. 3-6 days'
        WHEN delivery_days < 14  THEN '3. 7-13 days'
        WHEN delivery_days < 21  THEN '4. 14-20 days'
        ELSE                          '5. 21+ days'
    END
ORDER BY delivery_speed;


-- G. Same-state vs cross-state shipping (orders with exactly one seller)
SELECT
    CASE WHEN seller_state = customer_state THEN 'Same state' ELSE 'Different state' END AS route,
    COUNT(*)                                                                    AS orders,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))              AS pct_of_orders,
    CAST(AVG(delivery_days) AS DECIMAL(6,1))                                    AS avg_delivery_days,
    CAST(AVG(1.0 * promised_days) AS DECIMAL(6,1))                              AS avg_promised_days,
    CAST(100.0 * SUM(is_late) / COUNT(*) AS DECIMAL(5,1))                       AS pct_late,
    CAST(AVG(review_score) AS DECIMAL(4,2))                                     AS avg_review,
    CAST(SUM(freight) / COUNT(*) AS DECIMAL(8,2))                               AS avg_freight_per_order
FROM #D
WHERE sellers = 1
GROUP BY CASE WHEN seller_state = customer_state THEN 'Same state' ELSE 'Different state' END;


DROP TABLE #Del;
DROP TABLE #Rev;
DROP TABLE #ItemAgg;
DROP TABLE #D;
