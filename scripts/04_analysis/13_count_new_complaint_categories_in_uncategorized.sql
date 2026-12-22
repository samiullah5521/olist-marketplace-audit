/*
==========================================================================
 File     : 04_analysis/13_count_new_complaint_categories_in_uncategorized.sql
 Category : Analysis (second-round complaint categories, first pass)
 Purpose  : Take the negative reviews that the 5 original categories did not
            catch and test 6 new complaint categories on them: refund &
            cancellation, stock availability, misleading description,
            shipping cost, invoice & documentation, product authenticity.
 When run : Read-only. Returns one row with the number of distinct reviews
            in each new category, still_uncategorized (match none),
            multiple_category_matches and total_uncategorized_reviews.
 Fixes vs. the SSMS draft:
            - Removed '%não veio nota%' / '%nao veio nota%': any comment with
              "não veio" is already caught by Missing Items, so it never
              reaches this step and these keywords could never match.
            - Renamed pricing_shipping to shipping_cost, to match the
              category name used in 15_refine_invoice_and_shipping_keywords.sql.
 Notes    : - Broad keywords ('%nota fiscal%') also match missing-item and
              wrong-product complaints that only mention the invoice; see
              15 and 16 for the refined lists and final counts.
            - '%documentação%' / '%documentacao%' currently match 0 reviews.
==========================================================================
*/

WITH BaseReviews AS
(
    SELECT
        review_id,
        LOWER(LTRIM(RTRIM(review_comment_message))) AS comment_text
    FROM order_reviews
    WHERE review_score IN (1, 2)
      AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
),
OriginalCategories AS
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
            OR comment_text LIKE '%faltou%'
            OR comment_text LIKE '%faltando%'
            OR comment_text LIKE '%não veio%'
            OR comment_text LIKE '%nao veio%'
            OR comment_text LIKE '%item falt%'
            OR comment_text LIKE '%produto falt%'
            OR comment_text LIKE '%incompleto%'
            OR comment_text LIKE '%peça falt%'
            OR comment_text LIKE '%peca falt%'
            OR comment_text LIKE '%produto errado%'
            OR comment_text LIKE '%produto diferente%'
            OR comment_text LIKE '%recebi outro%'
            OR comment_text LIKE '%veio outro%'
            OR comment_text LIKE '%não corresponde%'
            OR comment_text LIKE '%nao corresponde%'
            OR comment_text LIKE '%modelo errado%'
            OR comment_text LIKE '%cor errada%'
            OR comment_text LIKE '%tamanho errado%'
            OR comment_text LIKE '%defeito%'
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
            OR comment_text LIKE '%sem resposta%'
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
        THEN 0 ELSE 1 END AS is_uncategorized
    FROM BaseReviews
),
NewCategoryFlags AS
(
    SELECT
        review_id,
        comment_text,

        CASE WHEN
            comment_text LIKE '%reembolso%'
            OR comment_text LIKE '%estorno%'
            OR comment_text LIKE '%dinheiro de volta%'
            OR comment_text LIKE '%cancelar pedido%'
            OR comment_text LIKE '%cancelamento%'
        THEN 1 ELSE 0 END AS refund_cancellation,

        CASE WHEN
            comment_text LIKE '%sem estoque%'
            OR comment_text LIKE '%não tinha em estoque%'
            OR comment_text LIKE '%nao tinha em estoque%'
            OR comment_text LIKE '%indisponível%'
            OR comment_text LIKE '%indisponivel%'
            OR comment_text LIKE '%falta de estoque%'
        THEN 1 ELSE 0 END AS stock_availability,

        CASE WHEN
            comment_text LIKE '%propaganda enganosa%'
            OR comment_text LIKE '%diferente do anunciado%'
            OR comment_text LIKE '%não condiz com anúncio%'
            OR comment_text LIKE '%nao condiz com anuncio%'
            OR comment_text LIKE '%descrição incorreta%'
            OR comment_text LIKE '%descricao incorreta%'
        THEN 1 ELSE 0 END AS misleading_description,

        CASE WHEN
            comment_text LIKE '%frete muito caro%'
            OR comment_text LIKE '%frete caro%'
            OR comment_text LIKE '%valor do frete%'
            OR comment_text LIKE '%taxa de entrega%'
        THEN 1 ELSE 0 END AS shipping_cost,

        CASE WHEN
            comment_text LIKE '%nota fiscal%'
            OR comment_text LIKE '%sem nota%'
            OR comment_text LIKE '%documentação%'
            OR comment_text LIKE '%documentacao%'
        THEN 1 ELSE 0 END AS invoice_documentation,

        CASE WHEN
            comment_text LIKE '%não é original%'
            OR comment_text LIKE '%nao e original%'
            OR comment_text LIKE '%produto falso%'
            OR comment_text LIKE '%réplica%'
            OR comment_text LIKE '%replica%'
            OR comment_text LIKE '%falsificado%'
        THEN 1 ELSE 0 END AS product_authenticity

    FROM OriginalCategories
    WHERE is_uncategorized = 1
),
Summary AS
(
    SELECT *,
        refund_cancellation + stock_availability +
        misleading_description + shipping_cost +
        invoice_documentation + product_authenticity AS category_matches
    FROM NewCategoryFlags
)
SELECT
    COUNT(DISTINCT CASE WHEN refund_cancellation = 1
        THEN review_id END) AS refund_cancellation,

    COUNT(DISTINCT CASE WHEN stock_availability = 1
        THEN review_id END) AS stock_availability,

    COUNT(DISTINCT CASE WHEN misleading_description = 1
        THEN review_id END) AS misleading_description,

    COUNT(DISTINCT CASE WHEN shipping_cost = 1
        THEN review_id END) AS shipping_cost,

    COUNT(DISTINCT CASE WHEN invoice_documentation = 1
        THEN review_id END) AS invoice_documentation,

    COUNT(DISTINCT CASE WHEN product_authenticity = 1
        THEN review_id END) AS product_authenticity,

    COUNT(DISTINCT CASE WHEN category_matches = 0
        THEN review_id END) AS still_uncategorized,

    COUNT(DISTINCT CASE WHEN category_matches > 1
        THEN review_id END) AS multiple_category_matches,

    COUNT(DISTINCT review_id) AS total_uncategorized_reviews

FROM Summary;
