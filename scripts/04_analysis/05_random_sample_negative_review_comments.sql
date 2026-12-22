/*
==========================================================================
 File     : 04_analysis/05_random_sample_negative_review_comments.sql
 Category : Analysis (negative reviews)
 Purpose  : Read a random mix of negative review comments (not only the
            newest) to find common complaint themes and keywords. These
            keywords are used in 06_negative_review_complaint_categories.sql.
 When run : Read-only. Returns 30 random negative reviews (score 1 or 2)
            that have a non-empty comment. ORDER BY NEWID() shuffles the
            rows, so each run returns a different sample.
==========================================================================
*/

SELECT TOP 30
    review_score,
    review_comment_message
FROM order_reviews
WHERE review_score IN (1, 2)
  AND review_comment_message IS NOT NULL
  AND LTRIM(RTRIM(review_comment_message)) <> ''
ORDER BY NEWID();
