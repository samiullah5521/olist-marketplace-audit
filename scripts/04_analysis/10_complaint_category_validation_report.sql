/*
==========================================================================
 File     : 04_analysis/10_complaint_category_validation_report.sql
 Category : Analysis (complaint classification + accuracy report)
 Purpose  : Final complaint classification of negative reviews (score 1 or
            2) into 5 categories with the refined keyword lists, shown next
            to the manual accuracy check of each category, so the counts
            can be trusted (or not) in the final report.
 How it works (CTE steps):
   BaseReviews       - negative reviews that have a message
   CategoryFlags     - 1/0 flag per category from keyword matches
   CategoryMatches   - one row per (review, matched category)
   CategoryCounts    - distinct reviews per category
   ReviewOverlap /
   OverlapCounts     - how many reviews fall into more than one category
   OverallCounts     - distinct reviews in at least one category
   ValidationResults - HARD-CODED numbers from the manual check of
                       30-review samples (09_sample_reviews_per_complaint_category.sql):
                       earlier count, sample size, genuine, false positives
 When run : Read-only. One row per category plus an OVERALL row with:
            previously_recorded_count, current_keyword_matches, sample_size,
            genuine_reviews, false_positives, sample_precision_percentage
            (genuine / sample size), reviews_with_multiple_categories and
            total_unique_complaint_reviews.
 Notes    : - previously_recorded_count and the sample results are typed in
              by hand. They do not update when the data or keywords change.
            - Only the message is searched; title-only reviews are skipped.
            - Counts use DISTINCT review_id, so they are slightly lower than
              row counts in 08_count_complaints_per_category_first_pass.sql.
==========================================================================
*/

WITH BaseReviews AS
(
    SELECT
        review_id,
        review_score,
        LOWER(review_comment_message) AS comment_text
    FROM order_reviews
    WHERE review_score IN (1, 2)
      AND review_comment_message IS NOT NULL
),

CategoryFlags AS
(
    SELECT
        review_id,

        CASE WHEN
               comment_text LIKE N'%não recebi%'
            OR comment_text LIKE '%nao recebi%'
            OR comment_text LIKE N'%não chegou%'
            OR comment_text LIKE '%nao chegou%'
            OR comment_text LIKE N'%não entreg%'
            OR comment_text LIKE '%nao entreg%'
            OR comment_text LIKE N'%produto não recebido%'
            OR comment_text LIKE '%produto nao recebido%'
        THEN 1 ELSE 0 END AS non_delivery,

        CASE WHEN
               comment_text LIKE '%faltou%'
            OR comment_text LIKE '%faltando%'
            OR comment_text LIKE N'%não veio%'
            OR comment_text LIKE '%nao veio%'
            OR comment_text LIKE '%item falt%'
            OR comment_text LIKE '%produto falt%'
            OR comment_text LIKE '%incompleto%'
            OR comment_text LIKE N'%peça falt%'
            OR comment_text LIKE '%peca falt%'
        THEN 1 ELSE 0 END AS missing_items,

        CASE WHEN
               comment_text LIKE '%produto errado%'
            OR comment_text LIKE '%produto diferente%'
            OR comment_text LIKE '%recebi outro%'
            OR comment_text LIKE '%veio outro%'
            OR comment_text LIKE N'%não corresponde%'
            OR comment_text LIKE '%nao corresponde%'
            OR comment_text LIKE '%modelo errado%'
            OR comment_text LIKE '%cor errada%'
            OR comment_text LIKE '%tamanho errado%'
        THEN 1 ELSE 0 END AS wrong_product,

        CASE WHEN
               comment_text LIKE '%defeito%'
            OR comment_text LIKE '%defeituoso%'
            OR comment_text LIKE '%quebrado%'
            OR comment_text LIKE '%danificado%'
            OR comment_text LIKE N'%não funciona%'
            OR comment_text LIKE '%nao funciona%'
            OR comment_text LIKE '%parou de funcionar%'
            OR comment_text LIKE '%mal funcionamento%'
            OR comment_text LIKE N'%péssima qualidade%'
            OR comment_text LIKE '%pessima qualidade%'
            OR comment_text LIKE '%produto estragado%'
            OR comment_text LIKE N'%má qualidade%'
            OR comment_text LIKE '%ma qualidade%'
        THEN 1 ELSE 0 END AS product_quality,

        CASE WHEN
               comment_text LIKE '%sem resposta%'
            OR comment_text LIKE N'%não responde%'
            OR comment_text LIKE '%nao responde%'
            OR comment_text LIKE N'%não consigo contato%'
            OR comment_text LIKE '%nao consigo contato%'
            OR comment_text LIKE N'%péssimo atendimento%'
            OR comment_text LIKE '%pessimo atendimento%'
            OR comment_text LIKE N'%não resolveram%'
            OR comment_text LIKE '%nao resolveram%'
            OR comment_text LIKE '%sem retorno%'
            OR comment_text LIKE N'%não obtive retorno%'
            OR comment_text LIKE '%nao obtive retorno%'
        THEN 1 ELSE 0 END AS customer_service

    FROM BaseReviews
),

CategoryMatches AS
(
    SELECT
        review_id,
        category
    FROM CategoryFlags
    CROSS APPLY
    (
        VALUES
            ('Non-delivery', non_delivery),
            ('Missing Items', missing_items),
            ('Wrong Product', wrong_product),
            ('Product Quality', product_quality),
            ('Customer Service', customer_service)
    ) AS C(category, is_match)
    WHERE is_match = 1
),

CategoryCounts AS
(
    SELECT
        category,
        COUNT(DISTINCT review_id) AS current_keyword_matches
    FROM CategoryMatches
    GROUP BY category
),

ReviewOverlap AS
(
    SELECT
        review_id,
        COUNT(DISTINCT category) AS category_count
    FROM CategoryMatches
    GROUP BY review_id
),

OverlapCounts AS
(
    SELECT
        COUNT(CASE WHEN category_count > 1 THEN 1 END)
            AS reviews_with_multiple_categories
    FROM ReviewOverlap
),

OverallCounts AS
(
    SELECT
        COUNT(DISTINCT review_id) AS total_unique_complaint_reviews
    FROM CategoryMatches
),

ValidationResults AS
(
    SELECT *
    FROM
    (
        VALUES
            ('Non-delivery', 2624, 30, 29, 1),
            ('Missing Items', 681, 30, 29, 1),
            ('Wrong Product', 247, 30, 26, 4),
            ('Product Quality', 577, 30, 28, 2),
            ('Customer Service', 237, 30, 27, 3)
    ) AS V
    (
        category,
        previously_recorded_count,
        sample_size,
        genuine_reviews,
        false_positives
    )
)

SELECT
    C.category AS report_category,
    V.previously_recorded_count,
    C.current_keyword_matches,
    V.sample_size,
    V.genuine_reviews,
    V.false_positives,

    CAST(
        100.0 * V.genuine_reviews / V.sample_size
        AS DECIMAL(5,1)
    ) AS sample_precision_percentage,

    O.reviews_with_multiple_categories,
    T.total_unique_complaint_reviews

FROM CategoryCounts C

INNER JOIN ValidationResults V
    ON C.category = V.category

CROSS JOIN OverlapCounts O
CROSS JOIN OverallCounts T

UNION ALL

SELECT
    'OVERALL' AS report_category,
    NULL,
    NULL,
    NULL,
    NULL,
    NULL,
    NULL,
    O.reviews_with_multiple_categories,
    T.total_unique_complaint_reviews

FROM OverlapCounts O
CROSS JOIN OverallCounts T

ORDER BY report_category;
