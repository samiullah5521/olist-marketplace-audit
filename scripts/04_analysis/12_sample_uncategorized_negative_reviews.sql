/*
==========================================================================
 File     : 04_analysis/12_sample_uncategorized_negative_reviews.sql
 Category : Analysis (classification coverage)
 Purpose  : Read negative reviews (score 1 or 2) that match none of the 5
            complaint categories of 10_complaint_category_validation_report.sql,
            to discover which complaint types the keyword lists are missing.
 When run : Read-only. Flags every negative review that has a message
            against the 5 keyword lists and returns the first 100 that match
            none of them (review_id, review_score, comment_text), ordered by
            review_id so the same 100 come back on every run.
 Finding  : This sample led to the 6 extra categories in
            13_count_new_complaint_categories_in_uncategorized.sql.
==========================================================================
*/

WITH BaseReviews AS
(
    SELECT
        review_id,
        review_score,
        LOWER(LTRIM(RTRIM(review_comment_message))) AS comment_text
    FROM order_reviews
    WHERE review_score IN (1, 2)
      AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
),

CategoryFlags AS
(
    SELECT *,
        CASE WHEN
            comment_text LIKE '%não recebi%'
            OR comment_text LIKE '%nao recebi%'
            OR comment_text LIKE '%não chegou%'
            OR comment_text LIKE '%nao chegou%'
            OR comment_text LIKE '%não entreg%'
            OR comment_text LIKE '%nao entreg%'
            OR comment_text LIKE '%produto não recebido%'
            OR comment_text LIKE '%produto nao recebido%'
        THEN 1 ELSE 0 END AS non_delivery,

        CASE WHEN
            comment_text LIKE '%faltou%'
            OR comment_text LIKE '%faltando%'
            OR comment_text LIKE '%não veio%'
            OR comment_text LIKE '%nao veio%'
            OR comment_text LIKE '%item falt%'
            OR comment_text LIKE '%produto falt%'
            OR comment_text LIKE '%incompleto%'
            OR comment_text LIKE '%peça falt%'
            OR comment_text LIKE '%peca falt%'
        THEN 1 ELSE 0 END AS missing_items,

        CASE WHEN
            comment_text LIKE '%produto errado%'
            OR comment_text LIKE '%produto diferente%'
            OR comment_text LIKE '%recebi outro%'
            OR comment_text LIKE '%veio outro%'
            OR comment_text LIKE '%não corresponde%'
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
            OR comment_text LIKE '%não funciona%'
            OR comment_text LIKE '%nao funciona%'
            OR comment_text LIKE '%parou de funcionar%'
            OR comment_text LIKE '%mal funcionamento%'
            OR comment_text LIKE '%péssima qualidade%'
            OR comment_text LIKE '%pessima qualidade%'
            OR comment_text LIKE '%produto estragado%'
            OR comment_text LIKE '%má qualidade%'
            OR comment_text LIKE '%ma qualidade%'
        THEN 1 ELSE 0 END AS product_quality,

        CASE WHEN
            comment_text LIKE '%sem resposta%'
            OR comment_text LIKE '%não responde%'
            OR comment_text LIKE '%nao responde%'
            OR comment_text LIKE '%não consigo contato%'
            OR comment_text LIKE '%nao consigo contato%'
            OR comment_text LIKE '%péssimo atendimento%'
            OR comment_text LIKE '%pessimo atendimento%'
            OR comment_text LIKE '%não resolveram%'
            OR comment_text LIKE '%nao resolveram%'
            OR comment_text LIKE '%sem retorno%'
            OR comment_text LIKE '%não obtive retorno%'
            OR comment_text LIKE '%nao obtive retorno%'
        THEN 1 ELSE 0 END AS customer_service

    FROM BaseReviews
)

SELECT TOP 100
    review_id,
    review_score,
    comment_text
FROM CategoryFlags
WHERE non_delivery = 0
  AND missing_items = 0
  AND wrong_product = 0
  AND product_quality = 0
  AND customer_service = 0
ORDER BY review_id;
