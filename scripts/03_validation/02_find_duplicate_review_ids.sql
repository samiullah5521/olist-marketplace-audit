/*
==========================================================================
 File     : 03_validation/02_find_duplicate_review_ids.sql
 Category : Data validation (duplicates)
 Purpose  : Find review_id values that appear more than once in
            order_reviews, because review_id alone failed the uniqueness
            check in 01_check_candidate_primary_key_duplicates.sql.
 When run : Read-only. Returns each repeated review_id with how many rows
            it has (review_count) and how many different orders it is
            attached to (unique_order_count), most repeated first.
==========================================================================
*/

SELECT
    review_id,
    COUNT(*) AS review_count,
    COUNT(DISTINCT order_id) AS unique_order_count
FROM order_reviews
GROUP BY review_id
HAVING COUNT(*) > 1
ORDER BY review_count DESC;
