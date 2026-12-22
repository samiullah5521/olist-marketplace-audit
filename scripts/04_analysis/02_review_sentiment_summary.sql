/*
==========================================================================
 File     : 04_analysis/02_review_sentiment_summary.sql
 Category : Analysis (customer satisfaction)
 Purpose  : One-line summary of all reviews: how many there are, the
            average score, and how many are positive, neutral or negative.
 When run : Read-only. Returns one row:
              total_reviews     - all review rows
              non_null_reviews  - reviews that have a score
              avg_score         - average score (1-5), 2 decimals
              positive_reviews  - score 4 or 5
              negative_reviews  - score 1 or 2
              neutral_reviews   - score 3
==========================================================================
*/

SELECT
    COUNT(*) AS total_reviews,
    COUNT(review_score) AS non_null_reviews,
    AVG(CAST(review_score AS DECIMAL(10,2))) AS avg_score,
    SUM(CASE WHEN review_score IN (4, 5) THEN 1 ELSE 0 END) AS positive_reviews,
    SUM(CASE WHEN review_score IN (1, 2) THEN 1 ELSE 0 END) AS negative_reviews,
    SUM(CASE WHEN review_score = 3 THEN 1 ELSE 0 END) AS neutral_reviews
FROM order_reviews;
