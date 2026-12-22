/*
==========================================================================
 File     : 04_analysis/03_latest_negative_reviews.sql
 Category : Analysis (negative reviews)
 Purpose  : Read the most recent negative reviews (score 1 or 2) to get a
            first feel for what customers complain about.
 When run : Read-only. Returns the 20 newest negative reviews with order_id,
            score, comment title, comment message and review date, newest
            first.
==========================================================================
*/

SELECT TOP 20
    order_id,
    review_score,
    review_comment_title,
    review_comment_message,
    review_creation_date
FROM order_reviews
WHERE review_score IN (1, 2)
ORDER BY review_creation_date DESC;
