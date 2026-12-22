/*
==========================================================================
 File     : 03_validation/07_check_negative_review_comment_availability.sql
 Category : Data validation (text completeness)
 Purpose  : Before classifying complaints by keywords, check how much text
            the negative reviews (score 1 or 2) actually have: a title, a
            message, both, or nothing.
 When run : Read-only. Returns one row with four counts (empty or
            space-only text counts as missing):
              both_available - title and message
              msg_only       - message but no title
              title_only     - title but no message
              both_missing   - no text at all (cannot be classified)
 Note     : title_only reviews (104 right now) are skipped by the
            complaint queries that only look at the message
            (04_analysis/10 and 11).
==========================================================================
*/

SELECT
    COUNT(CASE
        WHEN NULLIF(LTRIM(RTRIM(review_comment_title)), '') IS NOT NULL
         AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
        THEN 1
    END) AS both_available,

    COUNT(CASE
        WHEN NULLIF(LTRIM(RTRIM(review_comment_title)), '') IS NULL
         AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
        THEN 1
    END) AS msg_only,

    COUNT(CASE
        WHEN NULLIF(LTRIM(RTRIM(review_comment_title)), '') IS NOT NULL
         AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NULL
        THEN 1
    END) AS title_only,

    COUNT(CASE
        WHEN NULLIF(LTRIM(RTRIM(review_comment_title)), '') IS NULL
         AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NULL
        THEN 1
    END) AS both_missing

FROM order_reviews
WHERE review_score IN (1, 2);
