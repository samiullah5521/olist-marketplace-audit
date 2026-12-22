/*
==========================================================================
 File     : 03_validation/05_list_orders_with_multiple_reviews.sql
 Category : Data validation (inspecting multi-review orders)
 Purpose  : Look at the actual review rows of orders that have more than
            one review, to understand why (re-reviews, different scores,
            different dates) and decide how to handle them in analysis.
 When run : Read-only. Uses a CTE to find orders with more than one review,
            then lists every review of those orders (order_id, review_id,
            score, creation date, answer time, total reviews for the
            order), sorted by order and review date.
==========================================================================
*/

WITH MultipleReviews AS
(
    SELECT
        order_id,
        COUNT(*) AS total_reviews
    FROM order_reviews
    GROUP BY order_id
    HAVING COUNT(*) > 1
)
SELECT
    r.order_id,
    r.review_id,
    r.review_score,
    r.review_creation_date,
    r.review_answer_timestamp,
    m.total_reviews
FROM order_reviews r
INNER JOIN MultipleReviews m
    ON r.order_id = m.order_id
ORDER BY
    r.order_id,
    r.review_creation_date;
