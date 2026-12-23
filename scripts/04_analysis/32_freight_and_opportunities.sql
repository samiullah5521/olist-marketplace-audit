/*
==========================================================================
 File     : 04_analysis/32_freight_and_opportunities.sql
 Category : Analysis (Phase 7: what does freight tell us, where are the
            money opportunities, and what can't the data say?)
 Purpose  :   P. Checks (totals vs Phase 3).
              A. Freight vs product price per item (incl. freight > price).
              A2. Average freight by price band (is freight a flat fee?).
              B. Freight share of the order vs review score; repeated on
                 ON-TIME orders only, so late delivery doesn't explain it.
              C. Categories: freight % of GMV, freight > price, weight.
              D. What drives freight: weight band x same/other state.
              E. Small orders: how heavy is freight on cheap orders?
              F. Free-shipping threshold SCENARIO: freight charged on
                 orders above a threshold, and orders just below it.
              G. Payments: installments and order value.
 What the data CAN and CAN'T say about profit:
            - freight_value = the freight CHARGED for each item at checkout
              (paid by the customer as part of the order). It is NOT what
              Olist or the seller paid the carrier.
            - There is NO product cost, NO Olist commission rate, NO
              carrier cost, NO payment/installment fees, NO marketing cost
              and NO refund data. So nothing here is profit or margin.
              Every "opportunity" is sales value or freight charged.
 Scope    : Same as Phase 3: orders not canceled/unavailable, purchased
            2017-01-01 to 2018-08-31. Money = DECIMAL(12,2) per row.
 Reviews  : Order review = average of the order's reviews; negative <= 2.
 Late     : Delivery date after estimated date (as Phase 4).
 Caution  : Links between freight and reviews are correlation, not proof.
 When run : Read-only. Temporary tables are dropped at the end.
==========================================================================
*/

SET NOCOUNT ON;

-- One row per item in scope
IF OBJECT_ID('tempdb..#It') IS NOT NULL DROP TABLE #It;
SELECT
    I.order_id,
    CAST(ROUND(I.price, 2)         AS DECIMAL(12,2))               AS price,
    CAST(ROUND(I.freight_value, 2) AS DECIMAL(12,2))               AS freight,
    COALESCE(T.column2, P.product_category_name, 'unknown')        AS category,
    P.product_weight_g                                             AS weight_g,
    C.customer_state,
    S.seller_state
INTO #It
FROM orders O
JOIN order_items I    ON I.order_id   = O.order_id
JOIN customers C      ON C.customer_id = O.customer_id
JOIN sellers S        ON S.seller_id  = I.seller_id
LEFT JOIN products P  ON P.product_id = I.product_id
LEFT JOIN product_category_name_translation T ON T.column1 = P.product_category_name
WHERE O.order_status NOT IN ('canceled', 'unavailable')
  AND O.order_purchase_timestamp >= '2017-01-01'
  AND O.order_purchase_timestamp <  '2018-09-01';

-- One row per order: GMV, freight, review, lateness
IF OBJECT_ID('tempdb..#Ord') IS NOT NULL DROP TABLE #Ord;
SELECT
    X.order_id,
    X.gmv, X.freight,
    R.review_score,
    CASE WHEN O.order_delivered_customer_date IS NULL THEN NULL
         WHEN CAST(O.order_delivered_customer_date AS DATE) > O.order_estimated_delivery_date THEN 1
         ELSE 0 END                                                AS is_late
INTO #Ord
FROM (SELECT order_id, SUM(price) AS gmv, SUM(freight) AS freight FROM #It GROUP BY order_id) X
JOIN orders O ON O.order_id = X.order_id
LEFT JOIN (SELECT order_id, AVG(CAST(review_score AS DECIMAL(4,2))) AS review_score
           FROM order_reviews GROUP BY order_id) R ON R.order_id = X.order_id;


-- P. Checks (Phase 3: 97,905 orders, 13,449,529.68 BRL, 111,752 items)
SELECT
    COUNT(*)                                                       AS items,
    COUNT(DISTINCT order_id)                                       AS orders,
    SUM(price)                                                     AS product_gmv,
    SUM(freight)                                                   AS freight_charged,
    CAST(100.0 * SUM(freight) / SUM(price) AS DECIMAL(5,1))        AS freight_pct_of_gmv,
    SUM(CASE WHEN freight = 0 THEN 1 ELSE 0 END)                   AS items_free_freight,
    SUM(CASE WHEN weight_g IS NULL OR weight_g = 0 THEN 1 ELSE 0 END) AS items_without_weight
FROM #It;


-- A. Freight compared with the item's price
SELECT
    CASE WHEN freight = 0                 THEN '0. free'
         WHEN freight <  0.10 * price     THEN '1. under 10% of price'
         WHEN freight <  0.25 * price     THEN '2. 10-25%'
         WHEN freight <  0.50 * price     THEN '3. 25-50%'
         WHEN freight <= 1.00 * price     THEN '4. 50-100%'
         ELSE                                  '5. MORE than the price' END   AS freight_vs_price,
    COUNT(*)                                                                    AS items,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))              AS pct_of_items,
    CAST(100.0 * SUM(price) / SUM(SUM(price)) OVER () AS DECIMAL(5,1))          AS pct_of_gmv,
    CAST(AVG(price) AS DECIMAL(10,2))                                           AS avg_price,
    CAST(AVG(freight) AS DECIMAL(10,2))                                         AS avg_freight
FROM #It
GROUP BY CASE WHEN freight = 0                 THEN '0. free'
              WHEN freight <  0.10 * price     THEN '1. under 10% of price'
              WHEN freight <  0.25 * price     THEN '2. 10-25%'
              WHEN freight <  0.50 * price     THEN '3. 25-50%'
              WHEN freight <= 1.00 * price     THEN '4. 50-100%'
              ELSE                                  '5. MORE than the price' END
ORDER BY freight_vs_price;


-- A2. Average freight by PRICE band. Use this, not A, to judge whether freight is
--     flat: A groups by freight / price, so its averages mix the two.
SELECT
    CASE WHEN price < 25 THEN '1. under 25' WHEN price < 50 THEN '2. 25-49' WHEN price < 100 THEN '3. 50-99'
         WHEN price < 200 THEN '4. 100-199' WHEN price < 500 THEN '5. 200-499' ELSE '6. 500+' END   AS price_band,
    COUNT(*)                                                                    AS items,
    CAST(AVG(price) AS DECIMAL(10,2))                                           AS avg_price,
    CAST(AVG(freight) AS DECIMAL(10,2))                                         AS avg_freight,
    CAST(100.0 * SUM(freight) / SUM(price) AS DECIMAL(5,1))                     AS freight_pct_of_price
FROM #It
GROUP BY CASE WHEN price < 25 THEN '1. under 25' WHEN price < 50 THEN '2. 25-49' WHEN price < 100 THEN '3. 50-99'
         WHEN price < 200 THEN '4. 100-199' WHEN price < 500 THEN '5. 200-499' ELSE '6. 500+' END
ORDER BY price_band;


-- B. Freight share of the order vs review score
--    share = freight / (GMV + freight) = part of what the customer paid that was freight
--    B1: all reviewed orders.  B2: only orders delivered ON TIME (removes lateness).
WITH S AS
(
    SELECT
        CASE WHEN freight / NULLIF(gmv + freight, 0) < 0.10 THEN '1. under 10%'
             WHEN freight / NULLIF(gmv + freight, 0) < 0.20 THEN '2. 10-20%'
             WHEN freight / NULLIF(gmv + freight, 0) < 0.33 THEN '3. 20-33%'
             WHEN freight / NULLIF(gmv + freight, 0) < 0.50 THEN '4. 33-50%'
             ELSE                                                 '5. 50%+ (freight >= product)' END AS freight_share,
        review_score, is_late
    FROM #Ord
    WHERE review_score IS NOT NULL
)
SELECT
    freight_share,
    COUNT(*)                                                                                     AS reviewed_orders,
    CAST(AVG(review_score) AS DECIMAL(4,2))                                                      AS avg_review,
    CAST(100.0 * SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct_negative,
    CAST(100.0 * SUM(CASE WHEN is_late = 1 THEN 1 ELSE 0 END) / NULLIF(COUNT(is_late), 0) AS DECIMAL(5,1)) AS pct_late,
    SUM(CASE WHEN is_late = 0 THEN 1 ELSE 0 END)                                                 AS on_time_orders,
    CAST(AVG(CASE WHEN is_late = 0 THEN review_score END) AS DECIMAL(4,2))                       AS on_time_avg_review,
    CAST(100.0 * SUM(CASE WHEN is_late = 0 AND review_score <= 2 THEN 1 ELSE 0 END)
         / NULLIF(SUM(CASE WHEN is_late = 0 THEN 1 ELSE 0 END), 0) AS DECIMAL(5,1))              AS on_time_pct_negative
FROM S
GROUP BY freight_share
ORDER BY freight_share;


-- C. Categories: top 20 by GMV plus 'All other categories'
IF OBJECT_ID('tempdb..#CatRank') IS NOT NULL DROP TABLE #CatRank;
SELECT category, ROW_NUMBER() OVER (ORDER BY SUM(price) DESC) AS rn
INTO #CatRank
FROM #It GROUP BY category;

SELECT
    CASE WHEN K.rn <= 20 THEN I.category ELSE 'All other categories' END        AS category,
    COUNT(*)                                                                     AS items,
    SUM(I.price)                                                                 AS product_gmv,
    SUM(I.freight)                                                               AS freight_charged,
    CAST(100.0 * SUM(I.freight) / SUM(I.price) AS DECIMAL(5,1))                  AS freight_pct_of_gmv,
    CAST(AVG(I.freight) AS DECIMAL(8,2))                                         AS avg_freight_per_item,
    CAST(100.0 * SUM(CASE WHEN I.freight > I.price THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct_items_freight_over_price,
    CAST(AVG(I.weight_g / 1000.0) AS DECIMAL(6,2))                               AS avg_weight_kg
FROM #It I
JOIN #CatRank K ON K.category = I.category
GROUP BY CASE WHEN K.rn <= 20 THEN I.category ELSE 'All other categories' END
ORDER BY MIN(K.rn);


-- D. What drives freight? Weight band x route (same state or not)
SELECT
    CASE WHEN weight_g IS NULL OR weight_g = 0 THEN '0. unknown'
         WHEN weight_g <   500  THEN '1. under 0.5 kg'
         WHEN weight_g <  2000  THEN '2. 0.5-2 kg'
         WHEN weight_g <  5000  THEN '3. 2-5 kg'
         WHEN weight_g < 10000  THEN '4. 5-10 kg'
         ELSE                        '5. 10 kg+' END                             AS weight_band,
    COUNT(*)                                                                     AS items,
    CAST(AVG(CASE WHEN seller_state =  customer_state THEN freight END) AS DECIMAL(8,2)) AS avg_freight_same_state,
    CAST(AVG(CASE WHEN seller_state <> customer_state THEN freight END) AS DECIMAL(8,2)) AS avg_freight_other_state,
    CAST(100.0 * SUM(CASE WHEN freight > price THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct_freight_over_price
FROM #It
GROUP BY CASE WHEN weight_g IS NULL OR weight_g = 0 THEN '0. unknown'
              WHEN weight_g <   500  THEN '1. under 0.5 kg'
              WHEN weight_g <  2000  THEN '2. 0.5-2 kg'
              WHEN weight_g <  5000  THEN '3. 2-5 kg'
              WHEN weight_g < 10000  THEN '4. 5-10 kg'
              ELSE                        '5. 10 kg+' END
ORDER BY weight_band;


-- E. Small orders: freight weight on cheap orders (order level)
SELECT
    CASE WHEN gmv <  50 THEN '1. under 50'
         WHEN gmv < 100 THEN '2. 50-99'
         WHEN gmv < 200 THEN '3. 100-199'
         WHEN gmv < 500 THEN '4. 200-499'
         ELSE                '5. 500+' END                                       AS order_value,
    COUNT(*)                                                                     AS orders,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))               AS pct_of_orders,
    CAST(100.0 * SUM(gmv) / SUM(SUM(gmv)) OVER () AS DECIMAL(5,1))               AS pct_of_gmv,
    CAST(AVG(freight) AS DECIMAL(8,2))                                           AS avg_freight,
    CAST(100.0 * SUM(freight) / SUM(gmv + freight) AS DECIMAL(5,1))              AS freight_pct_of_amount_paid
FROM #Ord
GROUP BY CASE WHEN gmv <  50 THEN '1. under 50'
              WHEN gmv < 100 THEN '2. 50-99'
              WHEN gmv < 200 THEN '3. 100-199'
              WHEN gmv < 500 THEN '4. 200-499'
              ELSE                '5. 500+' END
ORDER BY order_value;


-- F. Free-shipping threshold SCENARIO (not a cost: freight CHARGED to customers)
--    For threshold T: orders at/above T (freight that someone would have to absorb
--    if shipping became free there) and orders just below T (T-20 to T-0.01),
--    the customers most likely to add an item to reach it.
SELECT
    T.threshold,
    SUM(CASE WHEN O.gmv >= T.threshold THEN 1 ELSE 0 END)                                     AS orders_at_or_above,
    CAST(100.0 * SUM(CASE WHEN O.gmv >= T.threshold THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct_orders_at_or_above,
    SUM(CASE WHEN O.gmv >= T.threshold THEN O.freight ELSE 0 END)                             AS freight_charged_at_or_above,
    CAST(100.0 * SUM(CASE WHEN O.gmv >= T.threshold THEN O.freight ELSE 0 END) / SUM(O.gmv) AS DECIMAL(5,1)) AS that_freight_pct_of_gmv,
    SUM(CASE WHEN O.gmv >= T.threshold - 20 AND O.gmv < T.threshold THEN 1 ELSE 0 END)        AS orders_just_below,
    CAST(100.0 * SUM(CASE WHEN O.gmv >= T.threshold - 20 AND O.gmv < T.threshold THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS pct_orders_just_below
FROM #Ord O
CROSS JOIN (VALUES (99.0), (149.0), (199.0)) T(threshold)
GROUP BY T.threshold
ORDER BY T.threshold;


-- G. Payments: installments (max per order) and order value
WITH P AS
(
    SELECT order_id,
           MAX(payment_installments)                                       AS installments,
           MAX(CASE WHEN payment_type = 'credit_card' THEN 1 ELSE 0 END)   AS uses_card
    FROM order_payments GROUP BY order_id
)
SELECT
    CASE WHEN P.installments IS NULL THEN '0. no payment record'
         WHEN P.installments <= 1    THEN '1. one payment'
         WHEN P.installments <= 3    THEN '2. 2-3 installments'
         WHEN P.installments <= 6    THEN '3. 4-6 installments'
         ELSE                             '4. 7+ installments' END             AS installments,
    COUNT(*)                                                                    AS orders,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1))              AS pct_of_orders,
    CAST(100.0 * SUM(O.gmv) / SUM(SUM(O.gmv)) OVER () AS DECIMAL(5,1))          AS pct_of_gmv,
    CAST(AVG(O.gmv) AS DECIMAL(10,2))                                           AS avg_order_gmv,
    CAST(AVG(O.review_score) AS DECIMAL(4,2))                                   AS avg_review
FROM #Ord O
LEFT JOIN P ON P.order_id = O.order_id
GROUP BY CASE WHEN P.installments IS NULL THEN '0. no payment record'
              WHEN P.installments <= 1    THEN '1. one payment'
              WHEN P.installments <= 3    THEN '2. 2-3 installments'
              WHEN P.installments <= 6    THEN '3. 4-6 installments'
              ELSE                             '4. 7+ installments' END
ORDER BY installments;


DROP TABLE #It;
DROP TABLE #Ord;
DROP TABLE #CatRank;
