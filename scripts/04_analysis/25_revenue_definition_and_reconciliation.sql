/*
==========================================================================
 File     : 04_analysis/25_revenue_definition_and_reconciliation.sql
 Category : Analysis (Phase 3, step 1: what exactly is "revenue"?)
 Purpose  : Before any revenue trend, define the metrics and prove the
            numbers are trustworthy. Olist has TWO money sources:
              - order_items.price / freight_value  (what was SOLD,
                one row per item in an order)
              - order_payments.payment_value       (what was CHARGED at
                checkout, one row per payment method used for an order)
            Sections:
              P. Precision check: are the money values exact cents?
              A. order_items profile (grain, nulls, zero/negative, spread)
              B. order_payments profile (types, several payments per order)
              C. Orders by status: how many have items / payments
              D. Per-order reconciliation: items (price + freight) vs paid
              E. Candidate totals under different status filters
              F. Orders per purchase month = a TIME-COVERAGE check only
                 (counts orders, not revenue; the trend comes in file 26)
              G. Canceled / unavailable orders that have payments
 Metric definitions used in this project (see DECISION_LOG.md):
            - Product GMV        = SUM(price): merchandise value sold
            - Freight charged    = SUM(freight_value): shipping charged to
                                   the customer, reported SEPARATELY
            - Order value        = Product GMV + Freight charged
            - Payments recorded  = SUM(payment_value): amounts charged at
                                   checkout, NOT settled money (the data
                                   has no refunds or chargebacks)
            None of these is Olist's own revenue (its commission is not in
            the data) and none is profit (no cost data exists).
 When run : Read-only. Temporary tables #Items, #Pays, #OrderMoney are
            dropped at the end.
 Units    : A: item rows. B: payment rows. C-E, G: distinct order_id.
            F: orders by month of order_purchase_timestamp.
            Money in Brazilian reais (BRL).
 Notes    : - price, freight_value and payment_value are stored as FLOAT,
              and section P shows they carry single-precision noise
              (58.9 is stored as 58.900001525878906). Every value is
              therefore rounded to 2 decimals and cast to DECIMAL(12,2)
              ONCE, at row level, before any sum.
            - Missing values are NOT replaced with zero: a missing price
              or freight gets its own reconciliation bucket.
==========================================================================
*/

SET NOCOUNT ON;

-- P. Precision check on the raw FLOAT columns
SELECT
    'order_items.price' AS money_column,
    SUM(CASE WHEN ABS(price * 100 - ROUND(price * 100, 0)) > 0.0001 THEN 1 ELSE 0 END) AS values_not_exact_cents,
    COUNT(*) AS all_values
FROM order_items
UNION ALL
SELECT 'order_items.freight_value',
    SUM(CASE WHEN ABS(freight_value * 100 - ROUND(freight_value * 100, 0)) > 0.0001 THEN 1 ELSE 0 END),
    COUNT(*)
FROM order_items
UNION ALL
SELECT 'order_payments.payment_value',
    SUM(CASE WHEN ABS(payment_value * 100 - ROUND(payment_value * 100, 0)) > 0.0001 THEN 1 ELSE 0 END),
    COUNT(*)
FROM order_payments;


-- Clean copies: exact cents as DECIMAL(12,2), NULLs kept as NULL
IF OBJECT_ID('tempdb..#Items') IS NOT NULL DROP TABLE #Items;
IF OBJECT_ID('tempdb..#Pays')  IS NOT NULL DROP TABLE #Pays;

SELECT
    order_id, order_item_id, product_id, seller_id,
    CAST(ROUND(price, 2)         AS DECIMAL(12,2)) AS price,
    CAST(ROUND(freight_value, 2) AS DECIMAL(12,2)) AS freight_value
INTO #Items
FROM order_items;

SELECT
    order_id, payment_sequential, payment_type, payment_installments,
    CAST(ROUND(payment_value, 2) AS DECIMAL(12,2)) AS payment_value
INTO #Pays
FROM order_payments;


-- A. order_items profile (grain: one row per item in an order)
SELECT
    COUNT(*)                                             AS item_rows,
    COUNT(DISTINCT order_id)                             AS orders_with_items,
    COUNT(DISTINCT CONCAT(order_id, '|', order_item_id)) AS distinct_order_item_keys,
    SUM(CASE WHEN price IS NULL THEN 1 ELSE 0 END)         AS null_price,
    SUM(CASE WHEN price <= 0 THEN 1 ELSE 0 END)            AS zero_or_negative_price,
    SUM(CASE WHEN freight_value IS NULL THEN 1 ELSE 0 END) AS null_freight,
    SUM(CASE WHEN freight_value = 0 THEN 1 ELSE 0 END)     AS zero_freight,
    SUM(CASE WHEN freight_value < 0 THEN 1 ELSE 0 END)     AS negative_freight,
    MIN(price)                          AS min_price,
    CAST(AVG(price) AS DECIMAL(12,2))   AS avg_price,
    MAX(price)                          AS max_price,
    SUM(price)                          AS product_gmv,
    SUM(freight_value)                  AS freight_charged
FROM #Items;

-- A2. Price spread (median vs average: is the average pulled up by expensive items?)
SELECT DISTINCT
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY price) OVER () AS p25_price,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY price) OVER () AS median_price,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY price) OVER () AS p75_price,
    PERCENTILE_CONT(0.99) WITHIN GROUP (ORDER BY price) OVER () AS p99_price
FROM #Items;

-- A3. Items per order
SELECT items_in_order, COUNT(*) AS orders
FROM (SELECT order_id, COUNT(*) AS items_in_order FROM #Items GROUP BY order_id) X
GROUP BY items_in_order
ORDER BY items_in_order;


-- B. order_payments profile (grain: one row per payment of an order)
SELECT
    payment_type,
    COUNT(*)                     AS payment_rows,
    COUNT(DISTINCT order_id)     AS orders,
    SUM(payment_value)           AS payments_recorded,
    SUM(CASE WHEN payment_value = 0 THEN 1 ELSE 0 END) AS zero_value_rows,
    CAST(AVG(CAST(payment_installments AS DECIMAL(6,2))) AS DECIMAL(6,1)) AS avg_installments
FROM #Pays
GROUP BY payment_type
ORDER BY payments_recorded DESC;

-- B2. How many orders were paid with more than one payment row?
SELECT payments_per_order, COUNT(*) AS orders
FROM (SELECT order_id, COUNT(*) AS payments_per_order FROM #Pays GROUP BY order_id) X
GROUP BY payments_per_order
ORDER BY payments_per_order;


-- Per-order money: items and payments aggregated SEPARATELY, then joined.
-- (Joining order_items to order_payments directly would multiply rows:
--  an order with 3 items and 2 payments would give 6 rows.)
-- missing_*_rows count item rows with a NULL value, so a NULL is visible
-- instead of silently ignored by SUM.
IF OBJECT_ID('tempdb..#OrderMoney') IS NOT NULL DROP TABLE #OrderMoney;

WITH ItemsPerOrder AS
(
    SELECT
        order_id,
        SUM(price)         AS product_gmv,
        SUM(freight_value) AS freight_charged,
        SUM(CASE WHEN price IS NULL THEN 1 ELSE 0 END)         AS missing_price_rows,
        SUM(CASE WHEN freight_value IS NULL THEN 1 ELSE 0 END) AS missing_freight_rows
    FROM #Items
    GROUP BY order_id
),
PaysPerOrder AS
(
    SELECT order_id, SUM(payment_value) AS paid
    FROM #Pays
    GROUP BY order_id
)
SELECT
    O.order_id,
    O.order_status,
    O.order_purchase_timestamp,
    O.order_approved_at,
    O.order_delivered_carrier_date,
    CASE WHEN I.order_id IS NOT NULL THEN 1 ELSE 0 END AS has_items,
    I.product_gmv,
    I.freight_charged,
    I.missing_price_rows,
    I.missing_freight_rows,
    P.paid
INTO #OrderMoney
FROM orders O
LEFT JOIN ItemsPerOrder I ON I.order_id = O.order_id
LEFT JOIN PaysPerOrder  P ON P.order_id = O.order_id;


-- C. Orders by status: which statuses carry money?
SELECT
    order_status,
    COUNT(*)                                             AS orders,
    SUM(has_items)                                       AS with_items,
    SUM(CASE WHEN paid IS NOT NULL THEN 1 ELSE 0 END)    AS with_payments,
    SUM(product_gmv)                                     AS product_gmv,
    SUM(freight_charged)                                 AS freight_charged,
    SUM(paid)                                            AS payments_recorded
FROM #OrderMoney
GROUP BY order_status
ORDER BY orders DESC;


-- D. Reconciliation per order: order value (price + freight) vs paid
SELECT
    CASE
        WHEN has_items = 0 AND paid IS NULL                        THEN '6. No items and no payment'
        WHEN has_items = 0                                         THEN '5. Payment but no items'
        WHEN missing_price_rows > 0 OR missing_freight_rows > 0    THEN '4. Items with a missing price or freight'
        WHEN paid IS NULL                                          THEN '3. Items but no payment'
        WHEN paid = product_gmv + freight_charged                  THEN '1. Equal to the cent'
        ELSE                                                            '2. Different'
    END AS reconciliation,
    COUNT(*) AS orders,
    SUM(paid - (product_gmv + freight_charged)) AS total_difference_paid_minus_order_value
FROM #OrderMoney
GROUP BY
    CASE
        WHEN has_items = 0 AND paid IS NULL                        THEN '6. No items and no payment'
        WHEN has_items = 0                                         THEN '5. Payment but no items'
        WHEN missing_price_rows > 0 OR missing_freight_rows > 0    THEN '4. Items with a missing price or freight'
        WHEN paid IS NULL                                          THEN '3. Items but no payment'
        WHEN paid = product_gmv + freight_charged                  THEN '1. Equal to the cent'
        ELSE                                                            '2. Different'
    END
ORDER BY reconciliation;

-- D2. For "Different" orders: is the customer charged MORE or LESS than the order value?
SELECT
    CASE WHEN paid > product_gmv + freight_charged THEN 'Paid more than order value'
         ELSE 'Paid less than order value' END AS direction,
    COUNT(*) AS orders,
    CAST(AVG(paid - (product_gmv + freight_charged)) AS DECIMAL(12,2)) AS avg_difference,
    SUM(paid - (product_gmv + freight_charged))                        AS total_difference
FROM #OrderMoney
WHERE has_items = 1 AND paid IS NOT NULL
  AND missing_price_rows = 0 AND missing_freight_rows = 0
  AND paid <> product_gmv + freight_charged
GROUP BY CASE WHEN paid > product_gmv + freight_charged THEN 'Paid more than order value'
              ELSE 'Paid less than order value' END;


-- E. Candidate totals under different status filters
SELECT 'All orders' AS scope,
       COUNT(*) AS orders,
       SUM(product_gmv)     AS product_gmv,
       SUM(freight_charged) AS freight_charged,
       SUM(product_gmv + freight_charged) AS order_value,
       SUM(paid) AS payments_recorded
FROM #OrderMoney
UNION ALL
SELECT 'Excluding canceled and unavailable', COUNT(*),
       SUM(product_gmv), SUM(freight_charged),
       SUM(product_gmv + freight_charged), SUM(paid)
FROM #OrderMoney
WHERE order_status NOT IN ('canceled', 'unavailable')
UNION ALL
SELECT 'Delivered only', COUNT(*),
       SUM(product_gmv), SUM(freight_charged),
       SUM(product_gmv + freight_charged), SUM(paid)
FROM #OrderMoney
WHERE order_status = 'delivered';


-- F. TIME-COVERAGE check: orders per purchase month (not a revenue trend)
SELECT
    FORMAT(order_purchase_timestamp, 'yyyy-MM') AS purchase_month,
    COUNT(*) AS orders,
    SUM(CASE WHEN order_status = 'delivered' THEN 1 ELSE 0 END) AS delivered_orders,
    MIN(order_purchase_timestamp) AS first_purchase,
    MAX(order_purchase_timestamp) AS last_purchase
FROM #OrderMoney
GROUP BY FORMAT(order_purchase_timestamp, 'yyyy-MM')
ORDER BY purchase_month;


-- G. Canceled / unavailable orders that have payment records.
--    The data has no refund or chargeback table, so we can only see how
--    far the order got; we cannot see whether the money was returned.
SELECT
    order_status,
    COUNT(*)                                                         AS orders_with_payment,
    SUM(CASE WHEN order_approved_at IS NOT NULL THEN 1 ELSE 0 END)   AS payment_approved,
    SUM(CASE WHEN order_delivered_carrier_date IS NOT NULL THEN 1 ELSE 0 END) AS handed_to_carrier,
    SUM(has_items)                                                   AS with_items,
    SUM(paid)                                                        AS payments_recorded
FROM #OrderMoney
WHERE order_status IN ('canceled', 'unavailable')
  AND paid IS NOT NULL
GROUP BY order_status;


DROP TABLE #OrderMoney;
DROP TABLE #Pays;
DROP TABLE #Items;
