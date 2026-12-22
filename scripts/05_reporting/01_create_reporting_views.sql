/*
==========================================================================
 File     : 05_reporting/01_create_reporting_views.sql
 Category : Reporting layer (Phase 8: data for the Power BI dashboard)
 Purpose  : Create schema rpt and the views Power BI imports. Each view
            uses the SAME rules as the analysis files, so the dashboard
            shows the same numbers as the findings notes.
              rpt.v_orders          one row per order (fact table)
              rpt.v_items           one row per order item
              rpt.v_customer_rfm    one row per customer (Phase 5 rules)
              rpt.v_seller_scorecard one row per seller (Phase 4 rules)
              rpt.v_cohort_retention one row per cohort x month (Phase 6)
              rpt.v_negative_reviews one row per negative review (Phase 2)
 Rules    : Scope = orders not canceled/unavailable, purchased
            2017-01-01 to 2018-08-31 (97,910 orders; 5 have no items).
            Money = SUM of row-level CAST(ROUND(x,2) AS DECIMAL(12,2)).
            Product GMV = SUM(price); freight = freight CHARGED to the
            customer (not cost). Nothing here is profit.
            Late = delivery DATE after estimated DATE (NULL = not
            delivered). Review = average of the order's reviews;
            negative = <= 2. Customer = customer_unique_id.
 When run : Creates schema rpt if missing, then CREATE OR ALTER VIEW, so
            it is safe to run again. Changes no existing table.
==========================================================================
*/

IF SCHEMA_ID('rpt') IS NULL EXEC('CREATE SCHEMA rpt');
GO

-- ------------------------------------------------------------------------
-- rpt.v_orders: one row per order in scope
-- ------------------------------------------------------------------------
CREATE OR ALTER VIEW rpt.v_orders
AS
WITH AllValid AS
(   -- every valid order ever, to find each customer's first-ever order
    SELECT O.order_id, C.customer_unique_id, O.order_purchase_timestamp,
           ROW_NUMBER() OVER (PARTITION BY C.customer_unique_id
                              ORDER BY O.order_purchase_timestamp, O.order_id) AS customer_order_no,
           MIN(O.order_purchase_timestamp) OVER (PARTITION BY C.customer_unique_id) AS first_purchase
    FROM dbo.orders O
    JOIN dbo.customers C ON C.customer_id = O.customer_id
    WHERE O.order_status NOT IN ('canceled', 'unavailable')
),
Items AS
(
    SELECT I.order_id,
           SUM(CAST(ROUND(I.price, 2) AS DECIMAL(12,2)))         AS product_gmv,
           SUM(CAST(ROUND(I.freight_value, 2) AS DECIMAL(12,2))) AS freight,
           COUNT(*)                                              AS items,
           COUNT(DISTINCT I.seller_id)                           AS sellers,
           MAX(I.shipping_limit_date)                            AS shipping_limit_date
    FROM dbo.order_items I
    GROUP BY I.order_id
),
MainCat AS
(   -- category of the order's most expensive item
    SELECT order_id, category
    FROM (SELECT I.order_id,
                 COALESCE(T.column2, P.product_category_name, 'unknown') AS category,
                 ROW_NUMBER() OVER (PARTITION BY I.order_id ORDER BY I.price DESC, I.order_item_id) AS rn
          FROM dbo.order_items I
          LEFT JOIN dbo.products P ON P.product_id = I.product_id
          LEFT JOIN dbo.product_category_name_translation T ON T.column1 = P.product_category_name) X
    WHERE rn = 1
),
Rev AS
(
    SELECT order_id, AVG(CAST(review_score AS DECIMAL(4,2))) AS review_score
    FROM dbo.order_reviews GROUP BY order_id
),
Pay AS
(
    SELECT order_id, MAX(payment_installments) AS installments,
           MAX(CASE WHEN payment_type = 'credit_card' THEN 1 ELSE 0 END) AS paid_by_card
    FROM dbo.order_payments GROUP BY order_id
)
SELECT
    O.order_id,
    A.customer_unique_id,
    C.customer_state,
    O.order_status,
    O.order_purchase_timestamp                                               AS purchased_at,
    CAST(O.order_purchase_timestamp AS DATE)                                 AS purchase_date,
    DATEPART(HOUR, O.order_purchase_timestamp)                               AS purchase_hour,
    COALESCE(IT.product_gmv, 0)                                              AS product_gmv,
    COALESCE(IT.freight, 0)                                                  AS freight_charged,
    COALESCE(IT.items, 0)                                                    AS items,
    COALESCE(IT.sellers, 0)                                                  AS sellers,
    CASE WHEN IT.sellers > 1 THEN 1 ELSE 0 END                               AS is_multi_seller,
    COALESCE(MC.category, 'no items')                                        AS main_category,
    CASE WHEN O.order_delivered_customer_date IS NULL THEN 0 ELSE 1 END     AS is_delivered,
    CAST(DATEDIFF(HOUR, O.order_purchase_timestamp, O.order_delivered_customer_date) / 24.0 AS DECIMAL(6,1)) AS delivery_days,
    DATEDIFF(DAY, CAST(O.order_purchase_timestamp AS DATE), O.order_estimated_delivery_date) AS promised_days,
    DATEDIFF(DAY, O.order_estimated_delivery_date, CAST(O.order_delivered_customer_date AS DATE)) AS days_vs_estimate,
    CASE WHEN O.order_delivered_customer_date IS NULL THEN NULL
         WHEN CAST(O.order_delivered_customer_date AS DATE) > O.order_estimated_delivery_date THEN 1
         ELSE 0 END                                                          AS is_late,
    CASE WHEN O.order_delivered_carrier_date IS NULL OR IT.shipping_limit_date IS NULL THEN NULL
         WHEN O.order_delivered_carrier_date > IT.shipping_limit_date THEN 1
         ELSE 0 END                                                          AS seller_missed_deadline,
    R.review_score,
    CASE WHEN R.review_score IS NULL THEN NULL
         WHEN R.review_score <= 2 THEN 1 ELSE 0 END                          AS is_negative_review,
    P.installments,
    P.paid_by_card,
    CASE WHEN A.customer_order_no = 1 THEN 1 ELSE 0 END                      AS is_first_order,
    A.customer_order_no,
    DATEFROMPARTS(YEAR(A.first_purchase), MONTH(A.first_purchase), 1)        AS cohort_month
FROM dbo.orders O
JOIN AllValid A      ON A.order_id     = O.order_id
JOIN dbo.customers C     ON C.customer_id  = O.customer_id
LEFT JOIN Items IT   ON IT.order_id    = O.order_id
LEFT JOIN MainCat MC ON MC.order_id    = O.order_id
LEFT JOIN Rev R      ON R.order_id     = O.order_id
LEFT JOIN Pay P      ON P.order_id     = O.order_id
WHERE O.order_purchase_timestamp >= '2017-01-01'
  AND O.order_purchase_timestamp <  '2018-09-01';
GO

-- ------------------------------------------------------------------------
-- rpt.v_items: one row per item of an in-scope order
-- ------------------------------------------------------------------------
CREATE OR ALTER VIEW rpt.v_items
AS
SELECT
    I.order_id,
    I.order_item_id,
    I.product_id,
    I.seller_id,
    COALESCE(T.column2, P.product_category_name, 'unknown')        AS category,
    CAST(ROUND(I.price, 2) AS DECIMAL(12,2))                       AS price,
    CAST(ROUND(I.freight_value, 2) AS DECIMAL(12,2))               AS freight_charged,
    CASE WHEN ROUND(I.freight_value, 2) > ROUND(I.price, 2) THEN 1 ELSE 0 END AS freight_over_price,
    CAST(P.product_weight_g / 1000.0 AS DECIMAL(8,3))              AS weight_kg,
    S.seller_state,
    C.customer_state,
    CASE WHEN S.seller_state = C.customer_state THEN 1 ELSE 0 END AS is_same_state
FROM dbo.orders O
JOIN dbo.order_items I    ON I.order_id    = O.order_id
JOIN dbo.customers C      ON C.customer_id = O.customer_id
JOIN dbo.sellers S        ON S.seller_id   = I.seller_id
LEFT JOIN dbo.products P  ON P.product_id  = I.product_id
LEFT JOIN dbo.product_category_name_translation T ON T.column1 = P.product_category_name
WHERE O.order_status NOT IN ('canceled', 'unavailable')
  AND O.order_purchase_timestamp >= '2017-01-01'
  AND O.order_purchase_timestamp <  '2018-09-01';
GO

-- ------------------------------------------------------------------------
-- rpt.v_customer_rfm: one row per customer (same rules as file 30)
-- ------------------------------------------------------------------------
CREATE OR ALTER VIEW rpt.v_customer_rfm
AS
WITH Cust AS
(
    SELECT customer_unique_id,
           COUNT(*)                                          AS orders,
           SUM(product_gmv)                                  AS monetary,
           MIN(purchased_at)                                 AS first_purchase,
           MAX(purchased_at)                                 AS last_purchase,
           DATEDIFF(DAY, MAX(purchased_at), '2018-09-01')    AS recency_days,
           AVG(review_score)                                 AS avg_review
    FROM rpt.v_orders
    GROUP BY customer_unique_id
),
Scored AS
(
    SELECT *,
           NTILE(5) OVER (ORDER BY recency_days DESC, customer_unique_id) AS r_score,
           NTILE(5) OVER (ORDER BY monetary ASC,      customer_unique_id) AS m_score
    FROM Cust
)
SELECT *,
    CASE WHEN orders >= 2 AND r_score >= 4  THEN '1. Champions (repeat, recent)'
         WHEN orders >= 2                   THEN '2. Repeat, slipping'
         WHEN r_score >= 4 AND m_score >= 4 THEN '3. New big spenders'
         WHEN r_score >= 4                  THEN '4. New, low/mid value'
         WHEN r_score  = 3                  THEN '5. Cooling'
         WHEN m_score >= 4                  THEN '6. Lost big spenders'
         ELSE                                    '7. Lost, low/mid value' END AS segment
FROM Scored;
GO

-- ------------------------------------------------------------------------
-- rpt.v_seller_scorecard: one row per seller (same rules as file 29)
-- Delivered orders with a delivery date only. A 2-seller order counts
-- once for EACH seller (own GMV only; shared lateness and review).
-- ------------------------------------------------------------------------
CREATE OR ALTER VIEW rpt.v_seller_scorecard
AS
WITH OS AS
(
    SELECT I.seller_id, I.order_id,
           SUM(CAST(ROUND(I.price, 2) AS DECIMAL(12,2))) AS seller_gmv,
           MAX(I.shipping_limit_date)                    AS shipping_limit_date
    FROM dbo.order_items I
    GROUP BY I.seller_id, I.order_id
),
Card AS
(
    SELECT
        X.seller_id,
        S.seller_state,
        COUNT(*)                                                                         AS orders,
        SUM(X.seller_gmv)                                                                AS gmv,
        SUM(O.is_late)                                                                   AS late_orders,
        100.0 * SUM(O.is_late) / COUNT(*)                                                AS pct_late,
        100.0 * SUM(CASE WHEN V.order_delivered_carrier_date > X.shipping_limit_date THEN 1 ELSE 0 END) / COUNT(*) AS pct_missed_deadline,
        AVG(O.review_score)                                                              AS avg_review,
        SUM(CASE WHEN O.review_score <= 2 THEN 1 ELSE 0 END)                             AS negative_orders,
        100.0 * SUM(CASE WHEN O.review_score <= 2 THEN 1 ELSE 0 END) / NULLIF(COUNT(O.review_score), 0) AS pct_negative
    FROM OS X
    JOIN rpt.v_orders O ON O.order_id  = X.order_id
    JOIN dbo.orders V       ON V.order_id  = X.order_id
    JOIN dbo.sellers S      ON S.seller_id = X.seller_id
    WHERE O.order_status = 'delivered' AND O.is_delivered = 1
    GROUP BY X.seller_id, S.seller_state
)
SELECT *,
    CASE WHEN orders < 30                        THEN '4. Small (<30 orders)'
         WHEN pct_late >= 15 OR avg_review < 3.8 THEN '3. Problem'
         WHEN pct_late >= 10 OR avg_review < 4.0 THEN '2. Watch'
         ELSE                                         '1. Good' END AS tier
FROM Card;
GO

-- ------------------------------------------------------------------------
-- rpt.v_cohort_retention: one row per cohort x month k (same rules as file 31)
-- Cohort = month of first-ever valid order; return = order on a later day;
-- pct_active is NULL when month k is not fully inside the data.
-- ------------------------------------------------------------------------
CREATE OR ALTER VIEW rpt.v_cohort_retention
AS
WITH AllValid AS
(
    SELECT C.customer_unique_id, O.order_purchase_timestamp AS purchased_at,
           ROW_NUMBER() OVER (PARTITION BY C.customer_unique_id
                              ORDER BY O.order_purchase_timestamp, O.order_id) AS order_no
    FROM dbo.orders O
    JOIN dbo.customers C ON C.customer_id = O.customer_id
    WHERE O.order_status NOT IN ('canceled', 'unavailable')
      AND O.order_purchase_timestamp < '2018-09-01'
),
FirstOrd AS
(
    SELECT customer_unique_id, CAST(purchased_at AS DATE) AS first_date,
           DATEFROMPARTS(YEAR(purchased_at), MONTH(purchased_at), 1) AS cohort_month
    FROM AllValid WHERE order_no = 1
),
Active AS
(
    SELECT F.cohort_month, DATEDIFF(MONTH, F.cohort_month, A.purchased_at) AS month_k,
           COUNT(DISTINCT F.customer_unique_id) AS active_customers
    FROM FirstOrd F
    JOIN AllValid A ON A.customer_unique_id = F.customer_unique_id
    WHERE A.order_no > 1 AND CAST(A.purchased_at AS DATE) > F.first_date
    GROUP BY F.cohort_month, DATEDIFF(MONTH, F.cohort_month, A.purchased_at)
),
Size AS
(
    SELECT cohort_month, COUNT(*) AS cohort_customers
    FROM FirstOrd WHERE cohort_month >= '2017-01-01' GROUP BY cohort_month
),
K AS
(
    SELECT k FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),(11),(12),
                          (13),(14),(15),(16),(17),(18),(19)) V(k)
)
SELECT
    S.cohort_month,
    K.k                                                                  AS month_k,
    S.cohort_customers,
    CASE WHEN DATEADD(MONTH, K.k, S.cohort_month) <= '2018-08-01'
         THEN COALESCE(A.active_customers, 0) END                        AS active_customers,
    CASE WHEN DATEADD(MONTH, K.k, S.cohort_month) <= '2018-08-01'
         THEN CAST(100.0 * COALESCE(A.active_customers, 0) / S.cohort_customers AS DECIMAL(6,2)) END AS pct_active
FROM Size S
CROSS JOIN K
LEFT JOIN Active A ON A.cohort_month = S.cohort_month AND A.month_k = K.k
WHERE DATEADD(MONTH, K.k, S.cohort_month) <= '2018-08-01';
GO

-- ------------------------------------------------------------------------
-- rpt.v_negative_reviews: one row per negative review (score 1-2), as in
-- Phase 2 (review_id level). Link to rpt.review_complaints by review_id.
-- order_id = one of its orders (a few review_ids cover several orders).
-- ------------------------------------------------------------------------
CREATE OR ALTER VIEW rpt.v_negative_reviews
AS
SELECT
    review_id,
    MIN(order_id)                                                         AS order_id,
    MIN(review_score)                                                     AS review_score,
    MIN(CAST(review_creation_date AS DATE))                               AS review_date,
    MAX(CASE WHEN NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL THEN 1 ELSE 0 END) AS has_text
FROM dbo.order_reviews
WHERE review_score IN (1, 2)
GROUP BY review_id;
GO
