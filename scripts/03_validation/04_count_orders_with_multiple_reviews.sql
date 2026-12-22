/*
==========================================================================
 File     : 03_validation/04_count_orders_with_multiple_reviews.sql
 Category : Data validation (one-to-many check)
 Purpose  : Check whether an order can have more than one review, which
            matters for joins (joining reviews to orders could duplicate
            order rows and inflate totals).
 When run : Read-only. Two result sets:
            1. orders_with_multiple_reviews: how many orders have more than
               one review row.
            2. Distribution: for each review_count (1, 2, 3, ...), how many
               orders have that many reviews.
==========================================================================
*/

-- 1. How many orders have multiple review records?
SELECT
    COUNT(*) AS orders_with_multiple_reviews
FROM (
    SELECT
        order_id,
        COUNT(*) AS review_count
    FROM order_reviews
    GROUP BY order_id
    HAVING COUNT(*) > 1
) AS multiple_reviews;


-- 2. Distribution of review records per order
SELECT
    review_count,
    COUNT(*) AS number_of_orders
FROM (
    SELECT
        order_id,
        COUNT(*) AS review_count
    FROM order_reviews
    GROUP BY order_id
) AS review_distribution
GROUP BY review_count
ORDER BY review_count;
