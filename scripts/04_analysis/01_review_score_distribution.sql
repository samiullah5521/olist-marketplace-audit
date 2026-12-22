/*
==========================================================================
 File     : 04_analysis/01_review_score_distribution.sql
 Category : Analysis (customer satisfaction)
 Purpose  : Show how customers rate their orders: how many reviews got each
            score from 1 to 5, and what share of all reviews that is.
 When run : Read-only. Returns review_score, total_reviews and
            review_percentage (share of all reviews, 2 decimals, adds up to
            100), ordered from score 1 to 5. Uses a window function
            (SUM(COUNT(*)) OVER ()) to get the grand total.
==========================================================================
*/

SELECT
    review_score,
    COUNT(*) AS total_reviews,
    CAST(
        COUNT(*) * 100.0 /
        SUM(COUNT(*)) OVER ()
        AS DECIMAL(5,2)
    ) AS review_percentage
FROM order_reviews
GROUP BY review_score
ORDER BY review_score;
