/*
==========================================================================
 File     : 04_analysis/16_final_new_complaint_category_counts.sql
 Category : Analysis (second-round complaint categories, final counts)
 Purpose  : Final counts for the 6 second-round complaint categories, using
            the REFINED invoice and shipping keyword lists from
            15_refine_invoice_and_shipping_keywords.sql (13 still uses the
            broad first-pass lists), plus how much of all negative feedback
            the 5 + 6 categories now explain.
 When run : Read-only. Two result sets:
            1. One row per new category with its number of distinct reviews
               (only reviews the 5 original categories did not catch).
            2. Coverage: negative reviews with a message, caught by the 5
               original categories, caught only by the 6 new ones, still
               uncategorized, and the uncategorized share.
 Note     : Counts are distinct review_ids. One review can match several
            new categories, so the per-category counts can add up to more
            than the reviews they cover.
==========================================================================
*/

WITH BaseReviews AS
(
    SELECT DISTINCT
        review_id,
        LOWER(LTRIM(RTRIM(review_comment_message))) AS comment_text
    FROM order_reviews
    WHERE review_score IN (1, 2)
      AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
),

OriginalFlag AS
(
    SELECT
        review_id,
        comment_text,
        CASE WHEN
               -- Non-delivery
               comment_text LIKE N'%não recebi%'        OR comment_text LIKE '%nao recebi%'
            OR comment_text LIKE N'%não chegou%'        OR comment_text LIKE '%nao chegou%'
            OR comment_text LIKE N'%não entreg%'        OR comment_text LIKE '%nao entreg%'
            OR comment_text LIKE N'%produto não recebido%' OR comment_text LIKE '%produto nao recebido%'
               -- Missing items
            OR comment_text LIKE '%faltou%'             OR comment_text LIKE '%faltando%'
            OR comment_text LIKE N'%não veio%'          OR comment_text LIKE '%nao veio%'
            OR comment_text LIKE '%item falt%'          OR comment_text LIKE '%produto falt%'
            OR comment_text LIKE '%incompleto%'
            OR comment_text LIKE N'%peça falt%'         OR comment_text LIKE '%peca falt%'
               -- Wrong product
            OR comment_text LIKE '%produto errado%'     OR comment_text LIKE '%produto diferente%'
            OR comment_text LIKE '%recebi outro%'       OR comment_text LIKE '%veio outro%'
            OR comment_text LIKE N'%não corresponde%'   OR comment_text LIKE '%nao corresponde%'
            OR comment_text LIKE '%modelo errado%'      OR comment_text LIKE '%cor errada%'
            OR comment_text LIKE '%tamanho errado%'
               -- Product quality
            OR comment_text LIKE '%defeito%'            OR comment_text LIKE '%defeituoso%'
            OR comment_text LIKE '%quebrado%'           OR comment_text LIKE '%danificado%'
            OR comment_text LIKE N'%não funciona%'      OR comment_text LIKE '%nao funciona%'
            OR comment_text LIKE '%parou de funcionar%' OR comment_text LIKE '%mal funcionamento%'
            OR comment_text LIKE N'%péssima qualidade%' OR comment_text LIKE '%pessima qualidade%'
            OR comment_text LIKE '%produto estragado%'
            OR comment_text LIKE N'%má qualidade%'      OR comment_text LIKE '%ma qualidade%'
               -- Customer service
            OR comment_text LIKE '%sem resposta%'
            OR comment_text LIKE N'%não responde%'      OR comment_text LIKE '%nao responde%'
            OR comment_text LIKE N'%não consigo contato%' OR comment_text LIKE '%nao consigo contato%'
            OR comment_text LIKE N'%péssimo atendimento%' OR comment_text LIKE '%pessimo atendimento%'
            OR comment_text LIKE N'%não resolveram%'    OR comment_text LIKE '%nao resolveram%'
            OR comment_text LIKE '%sem retorno%'
            OR comment_text LIKE N'%não obtive retorno%' OR comment_text LIKE '%nao obtive retorno%'
        THEN 1 ELSE 0 END AS in_original_categories
    FROM BaseReviews
),

NewCategoryMatches AS
(
    SELECT
        O.review_id,
        C.category
    FROM OriginalFlag O
    CROSS APPLY
    (
        VALUES
        (
            'Refund & Cancellation',
            CASE WHEN
                   O.comment_text LIKE '%reembolso%'
                OR O.comment_text LIKE '%estorno%'
                OR O.comment_text LIKE '%dinheiro de volta%'
                OR O.comment_text LIKE '%cancelar pedido%'
                OR O.comment_text LIKE '%cancelamento%'
            THEN 1 ELSE 0 END
        ),
        (
            'Stock Availability',
            CASE WHEN
                   O.comment_text LIKE '%sem estoque%'
                OR O.comment_text LIKE N'%não tinha em estoque%'
                OR O.comment_text LIKE '%nao tinha em estoque%'
                OR O.comment_text LIKE N'%indisponível%'
                OR O.comment_text LIKE '%indisponivel%'
                OR O.comment_text LIKE '%falta de estoque%'
            THEN 1 ELSE 0 END
        ),
        (
            'Misleading Product Description',
            CASE WHEN
                   O.comment_text LIKE '%propaganda enganosa%'
                OR O.comment_text LIKE '%diferente do anunciado%'
                OR O.comment_text LIKE N'%não condiz com anúncio%'
                OR O.comment_text LIKE '%nao condiz com anuncio%'
                OR O.comment_text LIKE N'%descrição incorreta%'
                OR O.comment_text LIKE '%descricao incorreta%'
            THEN 1 ELSE 0 END
        ),
        (
            'Shipping Cost / Freight Charges',     -- refined list (file 15)
            CASE WHEN
                   O.comment_text LIKE '%frete caro%'
                OR O.comment_text LIKE '%frete muito caro%'
                OR O.comment_text LIKE '%frete abusivo%'
                OR O.comment_text LIKE '%valor do frete%'
                OR O.comment_text LIKE N'%preço do frete%'
                OR O.comment_text LIKE '%preco do frete%'
                OR O.comment_text LIKE '%custo do frete%'
                OR O.comment_text LIKE '%frete elevado%'
                OR O.comment_text LIKE '%taxa de entrega%'
                OR O.comment_text LIKE N'%cobrança do frete%'
                OR O.comment_text LIKE '%cobranca do frete%'
                OR O.comment_text LIKE '%cobrou frete%'
                OR O.comment_text LIKE '%cobrado pelo frete%'
                OR O.comment_text LIKE '%paguei pelo frete%'
                OR O.comment_text LIKE N'%frete não compensa%'
                OR O.comment_text LIKE '%frete nao compensa%'
            THEN 1 ELSE 0 END
        ),
        (
            'Invoice & Documentation',             -- refined list (file 15)
            CASE WHEN
                   O.comment_text LIKE '%nota fiscal incorreta%'
                OR O.comment_text LIKE '%nota fiscal errada%'
                OR O.comment_text LIKE '%valor da nota fiscal%'
                OR O.comment_text LIKE '%nota fiscal com valor%'
                OR O.comment_text LIKE N'%não emitiu a nota fiscal%'
                OR O.comment_text LIKE '%nao emitiu a nota fiscal%'
                OR O.comment_text LIKE N'%sem emissão da nota fiscal%'
                OR O.comment_text LIKE '%sem emissao da nota fiscal%'
                OR O.comment_text LIKE '%nota fiscal em nome%'
                OR O.comment_text LIKE '%nome na nota fiscal%'
                OR O.comment_text LIKE N'%nota fiscal não foi emitida%'
                OR O.comment_text LIKE '%nota fiscal nao foi emitida%'
                OR O.comment_text LIKE '%nota fiscal com erro%'
                OR O.comment_text LIKE '%erro na nota fiscal%'
            THEN 1 ELSE 0 END
        ),
        (
            'Product Authenticity',
            CASE WHEN
                   O.comment_text LIKE N'%não é original%'
                OR O.comment_text LIKE '%nao e original%'
                OR O.comment_text LIKE '%produto falso%'
                OR O.comment_text LIKE N'%réplica%'
                OR O.comment_text LIKE '%replica%'
                OR O.comment_text LIKE '%falsificado%'
            THEN 1 ELSE 0 END
        )
    ) AS C(category, is_match)
    WHERE O.in_original_categories = 0
      AND C.is_match = 1
)

-- 1. Final counts per new category
SELECT
    category,
    COUNT(DISTINCT review_id) AS reviews
FROM NewCategoryMatches
GROUP BY category
ORDER BY reviews DESC;


-- 2. Coverage of all negative reviews with a message
WITH BaseReviews AS
(
    SELECT DISTINCT
        review_id,
        LOWER(LTRIM(RTRIM(review_comment_message))) AS comment_text
    FROM order_reviews
    WHERE review_score IN (1, 2)
      AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
),
Flags AS
(
    SELECT
        review_id,
        CASE WHEN
               comment_text LIKE N'%não recebi%' OR comment_text LIKE '%nao recebi%'
            OR comment_text LIKE N'%não chegou%' OR comment_text LIKE '%nao chegou%'
            OR comment_text LIKE N'%não entreg%' OR comment_text LIKE '%nao entreg%'
            OR comment_text LIKE N'%produto não recebido%' OR comment_text LIKE '%produto nao recebido%'
            OR comment_text LIKE '%faltou%' OR comment_text LIKE '%faltando%'
            OR comment_text LIKE N'%não veio%' OR comment_text LIKE '%nao veio%'
            OR comment_text LIKE '%item falt%' OR comment_text LIKE '%produto falt%'
            OR comment_text LIKE '%incompleto%' OR comment_text LIKE N'%peça falt%' OR comment_text LIKE '%peca falt%'
            OR comment_text LIKE '%produto errado%' OR comment_text LIKE '%produto diferente%'
            OR comment_text LIKE '%recebi outro%' OR comment_text LIKE '%veio outro%'
            OR comment_text LIKE N'%não corresponde%' OR comment_text LIKE '%nao corresponde%'
            OR comment_text LIKE '%modelo errado%' OR comment_text LIKE '%cor errada%' OR comment_text LIKE '%tamanho errado%'
            OR comment_text LIKE '%defeito%' OR comment_text LIKE '%defeituoso%'
            OR comment_text LIKE '%quebrado%' OR comment_text LIKE '%danificado%'
            OR comment_text LIKE N'%não funciona%' OR comment_text LIKE '%nao funciona%'
            OR comment_text LIKE '%parou de funcionar%' OR comment_text LIKE '%mal funcionamento%'
            OR comment_text LIKE N'%péssima qualidade%' OR comment_text LIKE '%pessima qualidade%'
            OR comment_text LIKE '%produto estragado%' OR comment_text LIKE N'%má qualidade%' OR comment_text LIKE '%ma qualidade%'
            OR comment_text LIKE '%sem resposta%'
            OR comment_text LIKE N'%não responde%' OR comment_text LIKE '%nao responde%'
            OR comment_text LIKE N'%não consigo contato%' OR comment_text LIKE '%nao consigo contato%'
            OR comment_text LIKE N'%péssimo atendimento%' OR comment_text LIKE '%pessimo atendimento%'
            OR comment_text LIKE N'%não resolveram%' OR comment_text LIKE '%nao resolveram%'
            OR comment_text LIKE '%sem retorno%'
            OR comment_text LIKE N'%não obtive retorno%' OR comment_text LIKE '%nao obtive retorno%'
        THEN 1 ELSE 0 END AS in_original,
        CASE WHEN
               comment_text LIKE '%reembolso%' OR comment_text LIKE '%estorno%'
            OR comment_text LIKE '%dinheiro de volta%' OR comment_text LIKE '%cancelar pedido%' OR comment_text LIKE '%cancelamento%'
            OR comment_text LIKE '%sem estoque%' OR comment_text LIKE N'%não tinha em estoque%' OR comment_text LIKE '%nao tinha em estoque%'
            OR comment_text LIKE N'%indisponível%' OR comment_text LIKE '%indisponivel%' OR comment_text LIKE '%falta de estoque%'
            OR comment_text LIKE '%propaganda enganosa%' OR comment_text LIKE '%diferente do anunciado%'
            OR comment_text LIKE N'%não condiz com anúncio%' OR comment_text LIKE '%nao condiz com anuncio%'
            OR comment_text LIKE N'%descrição incorreta%' OR comment_text LIKE '%descricao incorreta%'
            OR comment_text LIKE '%frete caro%' OR comment_text LIKE '%frete muito caro%' OR comment_text LIKE '%frete abusivo%'
            OR comment_text LIKE '%valor do frete%' OR comment_text LIKE N'%preço do frete%' OR comment_text LIKE '%preco do frete%'
            OR comment_text LIKE '%custo do frete%' OR comment_text LIKE '%frete elevado%' OR comment_text LIKE '%taxa de entrega%'
            OR comment_text LIKE N'%cobrança do frete%' OR comment_text LIKE '%cobranca do frete%' OR comment_text LIKE '%cobrou frete%'
            OR comment_text LIKE '%cobrado pelo frete%' OR comment_text LIKE '%paguei pelo frete%'
            OR comment_text LIKE N'%frete não compensa%' OR comment_text LIKE '%frete nao compensa%'
            OR comment_text LIKE '%nota fiscal incorreta%' OR comment_text LIKE '%nota fiscal errada%'
            OR comment_text LIKE '%valor da nota fiscal%' OR comment_text LIKE '%nota fiscal com valor%'
            OR comment_text LIKE N'%não emitiu a nota fiscal%' OR comment_text LIKE '%nao emitiu a nota fiscal%'
            OR comment_text LIKE N'%sem emissão da nota fiscal%' OR comment_text LIKE '%sem emissao da nota fiscal%'
            OR comment_text LIKE '%nota fiscal em nome%' OR comment_text LIKE '%nome na nota fiscal%'
            OR comment_text LIKE N'%nota fiscal não foi emitida%' OR comment_text LIKE '%nota fiscal nao foi emitida%'
            OR comment_text LIKE '%nota fiscal com erro%' OR comment_text LIKE '%erro na nota fiscal%'
            OR comment_text LIKE N'%não é original%' OR comment_text LIKE '%nao e original%'
            OR comment_text LIKE '%produto falso%' OR comment_text LIKE N'%réplica%' OR comment_text LIKE '%replica%'
            OR comment_text LIKE '%falsificado%'
        THEN 1 ELSE 0 END AS in_new
    FROM BaseReviews
)
SELECT
    COUNT(*) AS negative_reviews_with_message,
    SUM(in_original) AS caught_by_original_5,
    SUM(CASE WHEN in_original = 0 AND in_new = 1 THEN 1 ELSE 0 END) AS caught_only_by_new_6,
    SUM(CASE WHEN in_original = 0 AND in_new = 0 THEN 1 ELSE 0 END) AS still_uncategorized,
    CAST(100.0 * SUM(CASE WHEN in_original = 0 AND in_new = 0 THEN 1 ELSE 0 END) / COUNT(*)
         AS DECIMAL(5,1)) AS still_uncategorized_pct
FROM Flags;
