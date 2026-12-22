/*
==========================================================================
 File     : 04_analysis/23_test_candidate_rules_for_missed_complaints.sql
 Category : Analysis (Phase 2 fix: test new keywords BEFORE adding them)
 Purpose  : File 22 showed that the uncategorized 46.5% hides real
            complaints ("não foi entregue", "estou aguardando",
            "totalmente diferente", "falta", "qualidade", "troca"...).
            This file TESTS candidate keywords, one by one, before any of
            them goes into the classification (v4). For every candidate:
              A. How many reviews it matches, and how many of those are
                 NEW (today in no category) = the gain.
                 Plus an ORDER-DATA check: what % of the matched orders
                 were really not delivered / delivered late.
              B. Benchmark: the same order-data % for the v3 categories,
                 so A can be compared with something.
              C. 4 example NEW reviews per candidate, to judge precision
                 by reading (is the match a real complaint of that type?).
              D. Upper bound: if ALL candidates were adopted, how much of
                 the uncategorized group would still be left, and how many
                 of those leftovers have an order-data delivery problem
                 (= what a fact-based flag could still catch).
 When run : Read-only. Recreates the v3 classification (same rules as
            file 21) in temporary tables. Temporary tables are dropped.
 Units    : distinct review_id. A review is "not delivered" / "late" if
            ANY of its orders is (same rule as file 22, section D).
 How to read the order-data check:
            Across all negative reviews about 15% of orders were not
            delivered and about 27% were late. A Non-delivery keyword whose
            matches are far ABOVE that is backed by facts; one that sits
            at the average is probably catching other kinds of comment.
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

-- Order facts per review (a review counts if ANY of its orders matches)
IF OBJECT_ID('tempdb..#Facts') IS NOT NULL DROP TABLE #Facts;

SELECT
    B.review_id,
    MAX(CASE WHEN O.order_status <> 'delivered' THEN 1 ELSE 0 END) AS not_delivered,
    MAX(CASE WHEN O.order_delivered_customer_date > O.order_estimated_delivery_date
             THEN 1 ELSE 0 END) AS delivered_late,
    CASE WHEN EXISTS (SELECT 1 FROM #CategoryMatches M WHERE M.review_id = B.review_id)
         THEN 0 ELSE 1 END AS is_uncat
INTO #Facts
FROM #BaseReviews B
JOIN order_reviews R ON R.review_id = B.review_id
JOIN orders O        ON O.order_id  = R.order_id
GROUP BY B.review_id;


-- Candidate keywords to test (theme = the category it would go to)
IF OBJECT_ID('tempdb..#Cand') IS NOT NULL DROP TABLE #Cand;
CREATE TABLE #Cand (theme NVARCHAR(40), pattern NVARCHAR(100));

INSERT INTO #Cand (theme, pattern) VALUES
-- Non-delivery: the word-gap problem ("não FOI entregue") and other forms
(N'1 Non-delivery', N'%não foi entregue%'), (N'1 Non-delivery', N'%nao foi entregue%'),
(N'1 Non-delivery', N'%não foi recebido%'), (N'1 Non-delivery', N'%nao foi recebido%'),
(N'1 Non-delivery', N'%não recebemos%'),    (N'1 Non-delivery', N'%nao recebemos%'),
(N'1 Non-delivery', N'%não recebeu%'),      (N'1 Non-delivery', N'%nao recebeu%'),
(N'1 Non-delivery', N'%nunca chegou%'),     (N'1 Non-delivery', N'%não foi enviado%'),
(N'1 Non-delivery', N'%nao foi enviado%'),  (N'1 Non-delivery', N'%não me entregaram%'),
-- Waiting phrases (risky: "aguardando resposta/estorno" is not delivery)
(N'2 Waiting', N'%estou aguardando%'),   (N'2 Waiting', N'%estou esperando%'),
(N'2 Waiting', N'%ainda aguardando%'),   (N'2 Waiting', N'%aguardando o produto%'),
(N'2 Waiting', N'%aguardando a entrega%'), (N'2 Waiting', N'%aguardando meu%'),
(N'2 Waiting', N'%aguardando o pedido%'), (N'2 Waiting', N'%até agora nada%'),
(N'2 Waiting', N'%ate agora nada%'),     (N'2 Waiting', N'%até hoje nada%'),
(N'2 Waiting', N'%ate hoje nada%'),      (N'2 Waiting', N'%até agora não%'),
(N'2 Waiting', N'%ainda não%'),
-- Missing items
(N'3 Missing Items', N'% falta %'),      (N'3 Missing Items', N'% faltam %'),
(N'3 Missing Items', N'%comprei dois%'), (N'3 Missing Items', N'%comprei duas%'),
(N'3 Missing Items', N'%comprei 2 %'),   (N'3 Missing Items', N'%recebi um %'),
-- Wrong product / misleading
(N'4 Wrong/Misleading', N'%totalmente diferente%'), (N'4 Wrong/Misleading', N'%diferente da foto%'),
(N'4 Wrong/Misleading', N'%diferente do que%'),     (N'4 Wrong/Misleading', N'%diferente do site%'),
(N'4 Wrong/Misleading', N'%diferente do pedido%'),  (N'4 Wrong/Misleading', N'%outro produto%'),
(N'4 Wrong/Misleading', N'%nada a ver%'),
-- Product quality (other phrasings, and feminine/verb forms of "quebrado")
(N'5 Quality', N'%qualidade ruim%'),     (N'5 Quality', N'%baixa qualidade%'),
(N'5 Quality', N'%qualidade inferior%'), (N'5 Quality', N'%qualidade%ssima%'),
(N'5 Quality', N'%produto ruim%'),       (N'5 Quality', N'%material ruim%'),
(N'5 Quality', N'%mal acabad%'),         (N'5 Quality', N'%quebrada%'),
(N'5 Quality', N'%quebrou%'),            (N'5 Quality', N'%amassad%'),
(N'5 Quality', N'%riscad%'),             (N'5 Quality', N'%rasgad%'),
-- Returns / exchange (possible new category)
(N'6 Returns', N'%troca%'),              (N'6 Returns', N'%trocar%'),
(N'6 Returns', N'%devolver%'),           (N'6 Returns', N'%devolução%'),
(N'6 Returns', N'%devolucao%'),
-- Customer service
(N'7 Service', N'%entrar em contato%'),  (N'7 Service', N'%nenhuma resposta%'),
(N'7 Service', N'%nenhum retorno%'),     (N'7 Service', N'%ninguém responde%'),
(N'7 Service', N'%ninguem responde%'),   (N'7 Service', N'%não consigo%'),
(N'7 Service', N'%nao consigo%');


-- A. Each candidate: total matches, NEW matches, order-data check
SELECT
    C.theme,
    C.pattern,
    COUNT(*)        AS matches_total,
    SUM(F.is_uncat) AS matches_new,
    CAST(100.0 * SUM(F.not_delivered)  / COUNT(*) AS DECIMAL(5,1)) AS pct_not_delivered,
    CAST(100.0 * SUM(F.delivered_late) / COUNT(*) AS DECIMAL(5,1)) AS pct_late
FROM #Cand C
JOIN #BaseReviews B ON B.t LIKE C.pattern
JOIN #Facts F       ON F.review_id = B.review_id
GROUP BY C.theme, C.pattern
ORDER BY C.theme, matches_new DESC;


-- B. Benchmark: the same order-data % for v3 categories and for all reviews
SELECT
    M.category AS grp,
    COUNT(*) AS reviews,
    CAST(100.0 * SUM(F.not_delivered)  / COUNT(*) AS DECIMAL(5,1)) AS pct_not_delivered,
    CAST(100.0 * SUM(F.delivered_late) / COUNT(*) AS DECIMAL(5,1)) AS pct_late
FROM #CategoryMatches M
JOIN #Facts F ON F.review_id = M.review_id
GROUP BY M.category
UNION ALL
SELECT '~ ALL negative reviews', COUNT(*),
    CAST(100.0 * SUM(not_delivered)  / COUNT(*) AS DECIMAL(5,1)),
    CAST(100.0 * SUM(delivered_late) / COUNT(*) AS DECIMAL(5,1))
FROM #Facts
ORDER BY pct_not_delivered DESC;


-- C. 4 example NEW reviews per candidate (read them: real complaint or not?)
WITH S AS
(
    SELECT
        C.theme, C.pattern, F.not_delivered, F.delivered_late,
        LEFT(B.t, 230) AS review_text,
        ROW_NUMBER() OVER (PARTITION BY C.pattern ORDER BY B.review_id) AS rn
    FROM #Cand C
    JOIN #BaseReviews B ON B.t LIKE C.pattern
    JOIN #Facts F       ON F.review_id = B.review_id
    WHERE F.is_uncat = 1
)
SELECT theme, pattern, not_delivered, delivered_late, review_text
FROM S
WHERE rn <= 4
ORDER BY theme, pattern, rn;


-- D. Upper bound if ALL candidates were adopted
WITH Hit AS
(
    SELECT DISTINCT B.review_id
    FROM #Cand C
    JOIN #BaseReviews B ON B.t LIKE C.pattern
)
SELECT
    COUNT(*) AS uncategorized_now,
    SUM(CASE WHEN H.review_id IS NOT NULL THEN 1 ELSE 0 END) AS caught_by_candidates,
    SUM(CASE WHEN H.review_id IS NULL THEN 1 ELSE 0 END)     AS still_uncategorized,
    SUM(CASE WHEN H.review_id IS NULL AND (F.not_delivered = 1 OR F.delivered_late = 1)
             THEN 1 ELSE 0 END) AS leftover_with_order_problem,
    (SELECT COUNT(*) FROM #Facts) AS all_negative_reviews
FROM #Facts F
LEFT JOIN Hit H ON H.review_id = F.review_id
WHERE F.is_uncat = 1;


DROP TABLE #Cand;
DROP TABLE #Facts;
DROP TABLE #CategoryMatches;
DROP TABLE #BaseReviews;
