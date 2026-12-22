/*
==========================================================================
 File     : 04_analysis/04_negative_reviews_with_and_without_comments.sql
 Category : Analysis (negative reviews)
 Purpose  : Find out how many negative reviews (score 1 or 2) actually have
            a written comment, i.e. how much text there is to analyse.
 When run : Read-only. Returns one row:
              total_negative_reviews                  - all score 1-2 reviews
              total_negative_reviews_with_comments    - comment is not empty
              total_negative_reviews_without_comments - comment is NULL or
                                                        only spaces
==========================================================================
*/

SELECT
    COUNT(*) AS total_negative_reviews,

    SUM(CASE
        WHEN review_comment_message IS NOT NULL
         AND RTRIM(LTRIM(review_comment_message)) <> ''
        THEN 1 ELSE 0
    END) AS total_negative_reviews_with_comments,

    SUM(CASE
        WHEN review_comment_message IS NULL
          OR RTRIM(LTRIM(review_comment_message)) = ''
        THEN 1 ELSE 0
    END) AS total_negative_reviews_without_comments
FROM order_reviews
WHERE review_score IN (1, 2);
