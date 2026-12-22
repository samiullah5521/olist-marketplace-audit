/*
==========================================================================
 File     : 03_validation/03_profile_review_id_and_order_id_uniqueness.sql
 Category : Data validation (choosing the order_reviews primary key)
 Purpose  : Decide the right primary key for order_reviews. review_id is
            not unique on its own, so this checks whether
            (review_id, order_id) together is unique.
 When run : Read-only. Three result sets:
            1. Total rows, distinct review_ids, distinct orders and NULL
               review_ids.
            2. Number of (review_id, order_id) pairs that appear more than
               once. 0 means the pair can be the primary key.
            3. Number of review_ids that are attached to more than one
               order.
==========================================================================
*/

-- 1. Overall counts
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT review_id) AS distinct_review_ids,
    COUNT(DISTINCT order_id) AS distinct_orders,
    SUM(CASE
        WHEN review_id IS NULL THEN 1
        ELSE 0
    END) AS null_review_ids
FROM order_reviews;


-- 2. Duplicate (review_id, order_id) pairs
SELECT
    COUNT(*) AS duplicate_review_order_combinations
FROM (
    SELECT
        review_id,
        order_id
    FROM order_reviews
    GROUP BY
        review_id,
        order_id
    HAVING COUNT(*) > 1
) AS duplicates;


-- 3. review_ids used for more than one order
SELECT
    COUNT(*) AS review_ids_used_for_multiple_orders
FROM (
    SELECT review_id
    FROM order_reviews
    GROUP BY review_id
    HAVING COUNT(DISTINCT order_id) > 1
) AS repeated_reviews;
