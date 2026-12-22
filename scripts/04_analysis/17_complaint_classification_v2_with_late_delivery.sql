/*
==========================================================================
 File     : 04_analysis/17_complaint_classification_v2_with_late_delivery.sql
 Category : Analysis (final complaint classification, version 2)
 Purpose  : One-pass classification of every negative review (score 1 or 2)
            that has a message, into 12 complaint categories, to close the
            biggest gaps found after files 10-16:
              - NEW category "Late Delivery" (atraso, demora + delivery
                word, fora do prazo, ...)
              - Missing Items now also catches partial deliveries
                ("só recebi", "recebi apenas", "só veio", ...)
              - Wrong Product now also catches "veio errado", "mandaram
                errado", "produtos errados", ...
              - Invoice and Shipping Cost use the refined lists of file 15
 When run : Read-only. Two result sets:
            1. One row per category: number of distinct reviews and their
               share of all negative reviews with a message.
            2. Coverage: total reviews, reviews in at least one category,
               reviews in more than one category, uncategorized reviews and
               the uncategorized share.
 Notes    : - Keywords were checked on 15-review samples before use:
              "atras" 15/15 genuine, partial-delivery phrases 15/15,
              "veio errado" phrases 14/15. "demora" alone was only about
              2 in 3 genuine (many were about slow refunds), so it only
              counts when a delivery word (entreg, cheg, envi, despach,
              prazo, correio, transport) is also in the comment.
            - A review can be in several categories (for example late AND
              never received), so category counts add up to more than the
              categorized total. Do not add the category rows together.
            - Unlike file 16, the 6 second-round categories are applied to
              all reviews, not only to those the first 5 missed.
            - Line breaks in comments are replaced by spaces so phrases
              split across lines still match.
            - Product Quality: '%ma qualidade%' became '% ma qualidade%'
              (with a space) because it also matched "ótima qualidade" and
              "uma qualidade"; "péssima qualidade" has its own keyword.
              '%defeituoso%' was dropped because '%defeito%' covers it.
            - Uses two temporary tables (#BaseReviews, #CategoryMatches)
              that are dropped at the end; no database table is changed.
==========================================================================
*/

SET NOCOUNT ON;

IF OBJECT_ID('tempdb..#BaseReviews') IS NOT NULL DROP TABLE #BaseReviews;
IF OBJECT_ID('tempdb..#CategoryMatches') IS NOT NULL DROP TABLE #CategoryMatches;

-- Negative reviews with a message (one row per review_id)
SELECT DISTINCT
    review_id,
    LOWER(LTRIM(RTRIM(
        REPLACE(REPLACE(review_comment_message, CHAR(13), ' '), CHAR(10), ' ')
    ))) AS t
INTO #BaseReviews
FROM order_reviews
WHERE review_score IN (1, 2)
  AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL;

-- One row per (review, matched category)
WITH CategoryMatches AS
(
    SELECT
        B.review_id,
        C.category
    FROM #BaseReviews B
    CROSS APPLY
    (
        VALUES
        ('Non-delivery', CASE WHEN
               B.t LIKE N'%não recebi%'  OR B.t LIKE '%nao recebi%'
            OR B.t LIKE N'%não chegou%'  OR B.t LIKE '%nao chegou%'
            OR B.t LIKE N'%não entreg%'  OR B.t LIKE '%nao entreg%'
            OR B.t LIKE N'%produto não recebido%' OR B.t LIKE '%produto nao recebido%'
        THEN 1 ELSE 0 END),

        ('Late Delivery', CASE WHEN
               B.t LIKE '%atras%'                         -- atraso, atrasado, atrasou
            OR B.t LIKE '%fora do prazo%'
            OR B.t LIKE '%passou do prazo%'
            OR B.t LIKE N'%após o prazo%' OR B.t LIKE '%apos o prazo%'
            OR B.t LIKE '%depois do prazo%'
            OR B.t LIKE '%ultrapass%prazo%'
            OR B.t LIKE '%prazo%venc%'
            OR B.t LIKE '%prazo%expir%'
            OR B.t LIKE '%prazo%estour%'
            OR B.t LIKE '%entrega lenta%'
            OR (    B.t LIKE '%demor%'
                AND (   B.t LIKE '%entreg%' OR B.t LIKE '%cheg%'  OR B.t LIKE '%envi%'
                     OR B.t LIKE '%despach%' OR B.t LIKE '%prazo%' OR B.t LIKE '%correio%'
                     OR B.t LIKE '%transport%'))
        THEN 1 ELSE 0 END),

        ('Missing Items', CASE WHEN
               B.t LIKE '%faltou%'      OR B.t LIKE '%faltando%'
            OR B.t LIKE N'%não veio%'   OR B.t LIKE '%nao veio%'
            OR B.t LIKE '%item falt%'   OR B.t LIKE '%produto falt%'
            OR B.t LIKE '%incompleto%'
            OR B.t LIKE N'%peça falt%'  OR B.t LIKE '%peca falt%'
            -- partial delivery (added in v2)
            OR B.t LIKE N'%só recebi%'  OR B.t LIKE '%so recebi%'
            OR B.t LIKE N'%só veio%'    OR B.t LIKE '%so veio%'
            OR B.t LIKE N'%só chegou%'  OR B.t LIKE '%so chegou%'
            OR B.t LIKE N'%só foi entregue%' OR B.t LIKE '%so foi entregue%'
            OR B.t LIKE N'%só entregaram%'   OR B.t LIKE '%so entregaram%'
            OR B.t LIKE '%recebi apenas%'    OR B.t LIKE '%recebi somente%'
            OR B.t LIKE '%veio apenas%'      OR B.t LIKE '%veio somente%'
            OR B.t LIKE '%chegou apenas%'    OR B.t LIKE '%chegou somente%'
            OR B.t LIKE '%entregue apenas%'  OR B.t LIKE '%entregaram apenas%'
        THEN 1 ELSE 0 END),

        ('Wrong Product', CASE WHEN
               B.t LIKE '%produto errado%'  OR B.t LIKE '%produto diferente%'
            OR B.t LIKE '%recebi outro%'    OR B.t LIKE '%veio outro%'
            OR B.t LIKE N'%não corresponde%' OR B.t LIKE '%nao corresponde%'
            OR B.t LIKE '%modelo errado%'   OR B.t LIKE '%cor errada%'
            OR B.t LIKE '%tamanho errado%'
            -- wrong item phrases (added in v2)
            OR B.t LIKE '%veio errad%'      OR B.t LIKE '%veio trocad%'
            OR B.t LIKE '%enviaram errad%'  OR B.t LIKE '%mandaram errad%'
            OR B.t LIKE '%entregaram errad%'
            OR B.t LIKE '%produtos errados%' OR B.t LIKE '%item errado%'
        THEN 1 ELSE 0 END),

        ('Product Quality', CASE WHEN
               B.t LIKE '%defeito%'       OR B.t LIKE '%quebrado%'
            OR B.t LIKE '%danificado%'
            OR B.t LIKE N'%não funciona%' OR B.t LIKE '%nao funciona%'
            OR B.t LIKE '%parou de funcionar%' OR B.t LIKE '%mal funcionamento%'
            OR B.t LIKE N'%péssima qualidade%' OR B.t LIKE '%pessima qualidade%'
            OR B.t LIKE '%produto estragado%'
            OR B.t LIKE N'%má qualidade%' OR B.t LIKE '% ma qualidade%'
        THEN 1 ELSE 0 END),

        ('Customer Service', CASE WHEN
               B.t LIKE '%sem resposta%'
            OR B.t LIKE N'%não responde%'      OR B.t LIKE '%nao responde%'
            OR B.t LIKE N'%não consigo contato%' OR B.t LIKE '%nao consigo contato%'
            OR B.t LIKE N'%péssimo atendimento%' OR B.t LIKE '%pessimo atendimento%'
            OR B.t LIKE N'%não resolveram%'    OR B.t LIKE '%nao resolveram%'
            OR B.t LIKE '%sem retorno%'
            OR B.t LIKE N'%não obtive retorno%' OR B.t LIKE '%nao obtive retorno%'
        THEN 1 ELSE 0 END),

        ('Refund & Cancellation', CASE WHEN
               B.t LIKE '%reembolso%'   OR B.t LIKE '%estorno%'
            OR B.t LIKE '%dinheiro de volta%'
            OR B.t LIKE '%cancelar pedido%' OR B.t LIKE '%cancelamento%'
        THEN 1 ELSE 0 END),

        ('Stock Availability', CASE WHEN
               B.t LIKE '%sem estoque%'
            OR B.t LIKE N'%não tinha em estoque%' OR B.t LIKE '%nao tinha em estoque%'
            OR B.t LIKE N'%indisponível%' OR B.t LIKE '%indisponivel%'
            OR B.t LIKE '%falta de estoque%'
        THEN 1 ELSE 0 END),

        ('Misleading Product Description', CASE WHEN
               B.t LIKE '%propaganda enganosa%' OR B.t LIKE '%diferente do anunciado%'
            OR B.t LIKE N'%não condiz com anúncio%' OR B.t LIKE '%nao condiz com anuncio%'
            OR B.t LIKE N'%descrição incorreta%' OR B.t LIKE '%descricao incorreta%'
        THEN 1 ELSE 0 END),

        ('Shipping Cost / Freight Charges', CASE WHEN
               B.t LIKE '%frete caro%'     OR B.t LIKE '%frete muito caro%'
            OR B.t LIKE '%frete abusivo%'  OR B.t LIKE '%valor do frete%'
            OR B.t LIKE N'%preço do frete%' OR B.t LIKE '%preco do frete%'
            OR B.t LIKE '%custo do frete%' OR B.t LIKE '%frete elevado%'
            OR B.t LIKE '%taxa de entrega%'
            OR B.t LIKE N'%cobrança do frete%' OR B.t LIKE '%cobranca do frete%'
            OR B.t LIKE '%cobrou frete%'   OR B.t LIKE '%cobrado pelo frete%'
            OR B.t LIKE '%paguei pelo frete%'
            OR B.t LIKE N'%frete não compensa%' OR B.t LIKE '%frete nao compensa%'
        THEN 1 ELSE 0 END),

        ('Invoice & Documentation', CASE WHEN
               B.t LIKE '%nota fiscal incorreta%' OR B.t LIKE '%nota fiscal errada%'
            OR B.t LIKE '%valor da nota fiscal%'  OR B.t LIKE '%nota fiscal com valor%'
            OR B.t LIKE N'%não emitiu a nota fiscal%' OR B.t LIKE '%nao emitiu a nota fiscal%'
            OR B.t LIKE N'%sem emissão da nota fiscal%' OR B.t LIKE '%sem emissao da nota fiscal%'
            OR B.t LIKE '%nota fiscal em nome%'   OR B.t LIKE '%nome na nota fiscal%'
            OR B.t LIKE N'%nota fiscal não foi emitida%' OR B.t LIKE '%nota fiscal nao foi emitida%'
            OR B.t LIKE '%nota fiscal com erro%'  OR B.t LIKE '%erro na nota fiscal%'
        THEN 1 ELSE 0 END),

        ('Product Authenticity', CASE WHEN
               B.t LIKE N'%não é original%' OR B.t LIKE '%nao e original%'
            OR B.t LIKE '%produto falso%'   OR B.t LIKE N'%réplica%'
            OR B.t LIKE '%replica%'         OR B.t LIKE '%falsificado%'
        THEN 1 ELSE 0 END)
    ) AS C(category, is_match)
    WHERE C.is_match = 1
)
SELECT review_id, category
INTO #CategoryMatches
FROM CategoryMatches;


-- 1. Reviews per category
SELECT
    category,
    COUNT(DISTINCT review_id) AS reviews,
    CAST(100.0 * COUNT(DISTINCT review_id)
         / (SELECT COUNT(*) FROM #BaseReviews) AS DECIMAL(5,1)) AS pct_of_negative_reviews_with_message
FROM #CategoryMatches
GROUP BY category
ORDER BY reviews DESC;


-- 2. Coverage
WITH PerReview AS
(
    SELECT
        B.review_id,
        COUNT(DISTINCT M.category) AS category_count
    FROM #BaseReviews B
    LEFT JOIN #CategoryMatches M
        ON M.review_id = B.review_id
    GROUP BY B.review_id
)
SELECT
    COUNT(*) AS negative_reviews_with_message,
    SUM(CASE WHEN category_count >= 1 THEN 1 ELSE 0 END) AS categorized_reviews,
    SUM(CASE WHEN category_count > 1 THEN 1 ELSE 0 END) AS in_multiple_categories,
    SUM(CASE WHEN category_count = 0 THEN 1 ELSE 0 END) AS uncategorized_reviews,
    CAST(100.0 * SUM(CASE WHEN category_count = 0 THEN 1 ELSE 0 END) / COUNT(*)
         AS DECIMAL(5,1)) AS uncategorized_pct
FROM PerReview;

DROP TABLE #CategoryMatches;
DROP TABLE #BaseReviews;
