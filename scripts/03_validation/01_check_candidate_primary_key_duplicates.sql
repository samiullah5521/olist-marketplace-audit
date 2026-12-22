/*
==========================================================================
 File     : 03_validation/01_check_candidate_primary_key_duplicates.sql
 Category : Data validation (key uniqueness)
 Purpose  : Check whether the column(s) chosen as each table's primary key
            are really unique before adding primary key constraints.
 When run : Read-only. Returns one row per table with the candidate key,
            total_rows and unique_values. If total_rows = unique_values the
            key is unique; if not, the table has duplicates on that key.
            Composite keys are checked by concatenating their columns.
==========================================================================
*/

SELECT
    'orders' AS table_name,
    'order_id' AS candidate_key,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT order_id) AS unique_values
FROM orders

UNION ALL

SELECT
    'customers',
    'customer_id',
    COUNT(*),
    COUNT(DISTINCT customer_id)
FROM customers

UNION ALL

SELECT
    'products',
    'product_id',
    COUNT(*),
    COUNT(DISTINCT product_id)
FROM products

UNION ALL

SELECT
    'sellers',
    'seller_id',
    COUNT(*),
    COUNT(DISTINCT seller_id)
FROM sellers

UNION ALL

SELECT
    'order_reviews',
    'review_id',
    COUNT(*),
    COUNT(DISTINCT review_id)
FROM order_reviews

UNION ALL

SELECT
    'order_items',
    'order_id + order_item_id',
    COUNT(*),
    COUNT(DISTINCT CONCAT(order_id, '-', order_item_id))
FROM order_items

UNION ALL

SELECT
    'order_payments',
    'order_id + payment_sequential',
    COUNT(*),
    COUNT(DISTINCT CONCAT(order_id, '-', payment_sequential))
FROM order_payments;
