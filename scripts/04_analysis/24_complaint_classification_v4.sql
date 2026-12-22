/*
==========================================================================
 File     : 04_analysis/24_complaint_classification_v4.sql
 Category : Analysis (final complaint classification, version 4)
 Purpose  : Version 4 = version 3 (file 21) plus the keywords that PASSED
            the test in file 23 (gain + read examples + order-data check),
            and a second, FACT-BASED signal from the orders table.
              Text rules added in v4:
              - Non-delivery: the word-gap forms ("não FOI entregue",
                "não foi recebido / enviado"), "não recebemos", "não me
                entregaram", "nunca chegou", and specific waiting phrases
                ("aguardando o produto / a entrega / meu", "ainda
                aguardando").
              - Missing Items: "faltam", and "comprei dois / duas / 2" only
                together with a partial word (só, apenas, somente, um, uma).
              - Wrong Product: "totalmente diferente", "diferente do
                pedido", "nada a ver".
              - Misleading Description: "diferente da foto".
              - Product Quality: quebrada, quebrou, amassad, rasgad,
                ' riscad' (with a space: "arriscado" must not match),
                baixa qualidade, mal acabad, qualidade inferior / ruim.
              - Customer Service: nenhuma resposta, nenhum retorno,
                ninguém responde.
              Rejected in file 23 (too broad, NOT used): "ainda não",
              "estou aguardando", "estou esperando", "até agora não",
              "% falta %", "recebi um", "outro produto", "não consigo",
              "entrar em contato", "troca" / "devolução" (an action, not a
              cause).
            Fact-based signal (NOT a text category): a review whose order
            was never delivered, or was delivered after the estimated
            date. It catches delivery problems the customer did not put
            into words we can match.
 When run : Read-only. Result sets:
            1. Reviews per text category (v4).
            2. Text coverage (same layout as file 21, for comparison).
            3. Text + facts: every review in exactly one group:
               text category only / text + order problem /
               order problem only / neither.
            4. "Order problem only" split into never delivered vs late.
            5. 15 examples of "neither", to see what is still left.
 Units    : distinct review_id. A review has an order problem if ANY of
            its orders was not delivered or delivered late.
 Notes    : - Category counts add up to more than the categorized total:
              a review can be in several categories.
            - Same matching approach as v3: lower case, line breaks
              replaced by spaces, both spellings (não / nao).
            - Temporary tables only; no database table is changed.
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
            -- v4 (file 23): word gap ("não FOI entregue") and other forms
            OR B.t LIKE N'%não foi entregue%'  OR B.t LIKE '%nao foi entregue%'
            OR B.t LIKE N'%não foi recebido%'  OR B.t LIKE '%nao foi recebido%'
            OR B.t LIKE N'%não foi enviado%'   OR B.t LIKE '%nao foi enviado%'
            OR B.t LIKE N'%não recebemos%'     OR B.t LIKE '%nao recebemos%'
            OR B.t LIKE N'%não me entregaram%' OR B.t LIKE '%nao me entregaram%'
            OR B.t LIKE '%nunca chegou%'
            -- v4: still waiting for the parcel (specific forms only:
            -- "estou aguardando" alone also means waiting for a reply)
            OR B.t LIKE '%aguardando o produto%' OR B.t LIKE '%aguardando a entrega%'
            OR B.t LIKE '%aguardando meu%'       OR B.t LIKE '%ainda aguardando%'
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
            -- v4 (file 23)
            OR B.t LIKE '% faltam %'
            OR (    (B.t LIKE '%comprei dois%' OR B.t LIKE '%comprei duas%' OR B.t LIKE '%comprei 2 %')
                AND (B.t LIKE N'% só %' OR B.t LIKE '% so %' OR B.t LIKE '%apenas%'
                     OR B.t LIKE '%somente%' OR B.t LIKE '% um %' OR B.t LIKE '% uma %'
                     OR B.t LIKE '% 1 %'))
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
            -- v4 (file 23)
            OR B.t LIKE '%totalmente diferente%' OR B.t LIKE '%diferente do pedido%'
            OR B.t LIKE '%nada a ver%'
        THEN 1 ELSE 0 END),

        ('Product Quality', CASE WHEN
               B.t LIKE '%defeito%'       OR B.t LIKE '%quebrado%'
            OR B.t LIKE '%danificado%'
            OR B.t LIKE N'%não funciona%' OR B.t LIKE '%nao funciona%'
            OR B.t LIKE '%parou de funcionar%' OR B.t LIKE '%mal funcionamento%'
            OR B.t LIKE N'%péssima qualidade%' OR B.t LIKE '%pessima qualidade%'
            OR B.t LIKE '%produto estragado%'
            OR B.t LIKE N'%má qualidade%' OR B.t LIKE '% ma qualidade%'
            -- v4 (file 23); ' riscad' has a space so "arriscado" does not match
            OR B.t LIKE '%quebrada%'  OR B.t LIKE '%quebrou%'
            OR B.t LIKE '%amassad%'   OR B.t LIKE '%rasgad%'   OR B.t LIKE '% riscad%'
            OR B.t LIKE '%baixa qualidade%'    OR B.t LIKE '%mal acabad%'
            OR B.t LIKE '%qualidade inferior%' OR B.t LIKE '%qualidade ruim%'
        THEN 1 ELSE 0 END),

        ('Customer Service', CASE WHEN
               B.t LIKE '%sem resposta%'
            OR B.t LIKE N'%não responde%'      OR B.t LIKE '%nao responde%'
            OR B.t LIKE N'%não consigo contato%' OR B.t LIKE '%nao consigo contato%'
            OR B.t LIKE N'%péssimo atendimento%' OR B.t LIKE '%pessimo atendimento%'
            OR B.t LIKE N'%não resolveram%'    OR B.t LIKE '%nao resolveram%'
            OR B.t LIKE '%sem retorno%'
            OR B.t LIKE N'%não obtive retorno%' OR B.t LIKE '%nao obtive retorno%'
            -- v4 (file 23)
            OR B.t LIKE '%nenhuma resposta%' OR B.t LIKE '%nenhum retorno%'
            OR B.t LIKE N'%ninguém responde%' OR B.t LIKE '%ninguem responde%'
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
            -- v4 (file 23)
            OR B.t LIKE '%diferente da foto%'
        THEN 1 ELSE 0 END),

        -- v3: rules from files 18-19 (price/charge words only; no bare
        -- 'valor do frete', 'taxa de entrega' or 'paguei pelo frete')
        ('Shipping Cost / Freight Charges', CASE WHEN
               B.t LIKE '%frete%caro%'          -- caro, cara, caros, mais caro...
            OR B.t LIKE '%frete% alto%'         -- space: "faltou" must not match
            OR B.t LIKE '%frete%mais em conta%' OR B.t LIKE '%taxa de entrega%mais em conta%'
            OR B.t LIKE '%frete abusivo%'       OR B.t LIKE '%frete absurdo%'
            OR B.t LIKE '%frete elevado%'       OR B.t LIKE '%frete duplicado%'
            OR B.t LIKE '%valor do frete%absurd%'
            OR B.t LIKE N'%preço do frete%'     OR B.t LIKE '%preco do frete%'
            OR B.t LIKE '%custo do frete%'
            OR B.t LIKE N'%cobrança do frete%'  OR B.t LIKE '%cobranca do frete%'
            OR B.t LIKE '%cobraram frete%'      OR B.t LIKE '%cobrou frete%'
            OR B.t LIKE '%cobram frete%'
            OR B.t LIKE '%frete cobrado%'       OR B.t LIKE '%cobrado pelo frete%'
            OR B.t LIKE '%frete duas vezes%'
            OR B.t LIKE '%cobrar a taxa de entrega%' OR B.t LIKE '%cobra a taxa de entrega%'
            OR B.t LIKE '%taxa de entrega cara%'     OR B.t LIKE '%taxa de entrega alta%'
            OR B.t LIKE '%pagaria frete%'
            OR B.t LIKE N'%frete não compensa%' OR B.t LIKE '%frete nao compensa%'
        THEN 1 ELSE 0 END),

        -- v3: the invoice must be MENTIONED and a PROBLEM phrase must be present
        ('Invoice & Documentation', CASE WHEN
            (      B.t LIKE '%nota fiscal%' OR B.t LIKE '%nota fical%'
                OR B.t LIKE '% nf %' OR B.t LIKE '% nf.%' OR B.t LIKE '% nf,%'
                OR B.t LIKE 'nf %'   OR B.t LIKE '% nf'
                OR B.t LIKE '% nfe %' OR B.t LIKE '% nfe.%' OR B.t LIKE '% nfe,%' OR B.t LIKE '% nfe'
                OR B.t LIKE '%nf-e%' OR B.t LIKE '%danfe%'
                OR B.t LIKE '%veio nota%' OR B.t LIKE '%veio a nota%'
                OR B.t LIKE '%recebi a nota%' OR B.t LIKE '%recebemos as notas%')
        AND
            (      B.t LIKE N'%não emitiu a nota%'      OR B.t LIKE '%nao emitiu a nota%'
                OR B.t LIKE N'%não emitiram a nota%'    OR B.t LIKE '%nao emitiram a nota%'
                OR B.t LIKE N'%não foi emitida%'        OR B.t LIKE '%nao foi emitida%'
                OR B.t LIKE N'%sem emissão da nota%'    OR B.t LIKE '%sem emissao da nota%'
                OR B.t LIKE N'%aguardando a emissão da nota%' OR B.t LIKE '%aguardando a emissao da nota%'
                OR B.t LIKE '%nem a nf%'                OR B.t LIKE '%nem a nota%'
                OR B.t LIKE '%sem nota fiscal%'
                OR B.t LIKE N'%não recebi a nota%'      OR B.t LIKE '%nao recebi a nota%'
                OR B.t LIKE N'%não recebemos as notas%' OR B.t LIKE '%nao recebemos as notas%'
                OR B.t LIKE N'%não veio a nota%'        OR B.t LIKE '%nao veio a nota%'
                OR B.t LIKE N'%não veio nota%'          OR B.t LIKE '%nao veio nota%'
                OR B.t LIKE N'%nota fiscal não veio%'   OR B.t LIKE '%nota fiscal nao veio%'
                OR B.t LIKE '%nota fiscal errada%'      OR B.t LIKE '%nota fiscal incorreta%'
                OR B.t LIKE '%nota fiscal com erro%'    OR B.t LIKE '%erro na nota%'
                OR B.t LIKE '%nota fiscal divergente%'  OR B.t LIKE '%valor divergente%'
                OR B.t LIKE '%valor incorreto%'         OR B.t LIKE '%valor da nota%'
                OR B.t LIKE '%nota fiscal com valor%'   OR B.t LIKE '%nota fiscal com o valor%'
                OR B.t LIKE '%nota fiscal em nome%'     OR B.t LIKE '%nome na nota%'
                OR B.t LIKE '%em nome de outra pessoa%')
        THEN 1 ELSE 0 END),

        -- v3 NEW: paid for home delivery but had to collect at the post office
        -- (file 20: 111 reviews, about 109 genuine; '%tive que pegar%' alone
        -- was dropped because it matched "tive que pegar estorno")
        ('Last-mile Failure (Pickup at Post Office)', CASE WHEN
               B.t LIKE '%retirar%correio%' OR B.t LIKE N'%retirar%agência%' OR B.t LIKE '%retirar%agencia%'
            OR B.t LIKE '%buscar%correio%'  OR B.t LIKE N'%buscar%agência%'  OR B.t LIKE '%buscar%agencia%'
            OR B.t LIKE '%pegar%correio%'   OR B.t LIKE N'%pegar%agência%'   OR B.t LIKE '%pegar%agencia%'
            OR B.t LIKE '%ir buscar%'       OR B.t LIKE '%ir retirar%'       OR B.t LIKE '%ir pegar%'
            OR B.t LIKE '%tive que retirar%' OR B.t LIKE '%tive que buscar%'
            OR B.t LIKE '%tive de retirar%'  OR B.t LIKE '%tive de buscar%'
            OR B.t LIKE '%deixaram no correio%' OR B.t LIKE '%ficou no correio%' OR B.t LIKE N'%deixaram na agência%'
            OR B.t LIKE '%aguardando retirada%' OR B.t LIKE N'%disponível para retirada%' OR B.t LIKE '%disponivel para retirada%'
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



-- Order facts per review (a review counts if ANY of its orders matches)
IF OBJECT_ID('tempdb..#Facts') IS NOT NULL DROP TABLE #Facts;

SELECT
    B.review_id,
    MAX(CASE WHEN O.order_status <> 'delivered' THEN 1 ELSE 0 END) AS not_delivered,
    MAX(CASE WHEN O.order_delivered_customer_date > O.order_estimated_delivery_date
             THEN 1 ELSE 0 END) AS delivered_late,
    CASE WHEN EXISTS (SELECT 1 FROM #CategoryMatches M WHERE M.review_id = B.review_id)
         THEN 1 ELSE 0 END AS has_text_category
INTO #Facts
FROM #BaseReviews B
JOIN order_reviews R ON R.review_id = B.review_id
JOIN orders O        ON O.order_id  = R.order_id
GROUP BY B.review_id;


-- 3. Text + facts: every review in exactly one group
SELECT
    CASE
        WHEN has_text_category = 1 AND (not_delivered = 1 OR delivered_late = 1) THEN '1. Text category + order problem'
        WHEN has_text_category = 1                                               THEN '2. Text category only'
        WHEN not_delivered = 1 OR delivered_late = 1                             THEN '3. Order problem only (no text match)'
        ELSE                                                                          '4. Neither (still unexplained)'
    END AS review_group,
    COUNT(*) AS reviews,
    CAST(100.0 * COUNT(*) / (SELECT COUNT(*) FROM #Facts) AS DECIMAL(5,1)) AS pct_of_negative_reviews_with_message
FROM #Facts
GROUP BY
    CASE
        WHEN has_text_category = 1 AND (not_delivered = 1 OR delivered_late = 1) THEN '1. Text category + order problem'
        WHEN has_text_category = 1                                               THEN '2. Text category only'
        WHEN not_delivered = 1 OR delivered_late = 1                             THEN '3. Order problem only (no text match)'
        ELSE                                                                          '4. Neither (still unexplained)'
    END
ORDER BY review_group;


-- 4. "Order problem only": never delivered vs delivered late
SELECT
    SUM(CASE WHEN not_delivered = 1 THEN 1 ELSE 0 END)                         AS never_delivered,
    SUM(CASE WHEN not_delivered = 0 AND delivered_late = 1 THEN 1 ELSE 0 END)  AS delivered_late_only,
    COUNT(*)                                                                    AS order_problem_only_total
FROM #Facts
WHERE has_text_category = 0
  AND (not_delivered = 1 OR delivered_late = 1);


-- 5. 15 examples of reviews still unexplained (no text category, no order problem)
SELECT TOP 15
    LEFT(B.t, 200) AS review_text
FROM #Facts F
JOIN #BaseReviews B ON B.review_id = F.review_id
WHERE F.has_text_category = 0
  AND F.not_delivered = 0
  AND F.delivered_late = 0
ORDER BY F.review_id;


DROP TABLE #Facts;
DROP TABLE #CategoryMatches;
DROP TABLE #BaseReviews;