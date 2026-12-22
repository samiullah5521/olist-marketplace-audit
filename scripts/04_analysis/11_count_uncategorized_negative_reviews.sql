/*
==========================================================================
 File     : 04_analysis/11_count_uncategorized_negative_reviews.sql
 Category : Analysis (classification coverage)
 Purpose  : Measure how many negative reviews with a written message do NOT
            fall into any of the 5 complaint categories of
            10_complaint_category_validation_report.sql. A high number means
            the keyword lists miss common complaint types.
 When run : Read-only. Flags each negative review (score 1 or 2) with a
            non-empty message against the same 5 keyword lists, marks it
            'Categorized' or 'Uncategorized', and returns
            uncategorized_reviews (the number of 'Uncategorized' review
            rows).
 Note     : The SSMS draft of this query started with an unused
            "WITH NegativeReviews AS (...)," followed by a second WITH,
            which is a syntax error; that unused part was removed here.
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

ClassifiedReviews AS
(
    SELECT
        *,
        CASE
            WHEN non_delivery = 1
              OR missing_items = 1
              OR wrong_product = 1
              OR product_quality = 1
              OR customer_service = 1
            THEN 'Categorized'
            ELSE 'Uncategorized'
        END AS review_status
    FROM CategoryFlags
)

SELECT
    COUNT(*) AS uncategorized_reviews
FROM ClassifiedReviews
WHERE review_status = 'Uncategorized';
