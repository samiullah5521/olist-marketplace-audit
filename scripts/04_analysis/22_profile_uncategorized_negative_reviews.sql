/*
==========================================================================
 File     : 04_analysis/22_profile_uncategorized_negative_reviews.sql
 Category : Analysis (Phase 2 check: what is in the uncategorized 46%?)
 Purpose  : After v3 (file 21), 4,999 of 10,758 negative reviews with a
            message (46.5%) are in no category. Before closing Phase 2,
            check whether a big complaint type is hiding there, WITHOUT
            guessing keywords: let the data show its own words.
              A. Length: how many uncategorized comments are very short
                 ("péssimo", "não recomendo") and may have no specific
                 reason to find?
              B. Most frequent single words in uncategorized comments.
              C. Most frequent two-word phrases (word pairs).
              D. Cross-check with ORDER data instead of text: were the
                 orders behind uncategorized reviews delivered late or
                 not delivered at all, compared with categorized ones?
 When run : Read-only. Recreates the v3 classification (same rules as
            file 21) in temporary tables, then profiles the reviews that
            got no category. Temporary tables are dropped at the end.
 Units    : A-C: distinct review_id. Word counts = number of REVIEWS that
            contain the word (a word repeated in one review counts once).
            D: distinct review_id; a review counts as late if ANY of its
            orders was delivered after the estimated date.
 Notes    : - Words shorter than 4 letters are skipped in B (de, o, que,
              não...); in C both words must have 3+ letters.
            - STRING_SPLIT(..., ' ', 1) needs compatibility level 160+
              (this database is 170).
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


-- Uncategorized reviews, with punctuation turned into spaces for word splitting
IF OBJECT_ID('tempdb..#Uncat') IS NOT NULL DROP TABLE #Uncat;

SELECT
    B.review_id,
    B.t,
    ' ' + TRANSLATE(B.t, '.,;:!?()"/-*+=_[]{}<>|#@%$&0123456789', REPLICATE(' ', 37)) + ' ' AS clean_t
INTO #Uncat
FROM #BaseReviews B
WHERE NOT EXISTS (SELECT 1 FROM #CategoryMatches M WHERE M.review_id = B.review_id);


-- A. Length of uncategorized comments (in words)
WITH Words AS
(
    SELECT U.review_id, COUNT(*) AS word_count
    FROM #Uncat U
    CROSS APPLY STRING_SPLIT(U.clean_t, ' ') S
    WHERE S.value <> ''
    GROUP BY U.review_id
)
SELECT
    CASE WHEN word_count <= 3  THEN '1. 1-3 words'
         WHEN word_count <= 10 THEN '2. 4-10 words'
         WHEN word_count <= 25 THEN '3. 11-25 words'
         ELSE                       '4. 26+ words' END AS comment_length,
    COUNT(*) AS reviews,
    CAST(100.0 * COUNT(*) / (SELECT COUNT(*) FROM #Uncat) AS DECIMAL(5,1)) AS pct_of_uncategorized
FROM Words
GROUP BY CASE WHEN word_count <= 3  THEN '1. 1-3 words'
              WHEN word_count <= 10 THEN '2. 4-10 words'
              WHEN word_count <= 25 THEN '3. 11-25 words'
              ELSE                       '4. 26+ words' END
ORDER BY comment_length;


-- B. Top 50 words (4+ letters) in uncategorized comments
SELECT TOP 50
    S.value AS word,
    COUNT(DISTINCT U.review_id) AS reviews_containing_word,
    CAST(100.0 * COUNT(DISTINCT U.review_id) / (SELECT COUNT(*) FROM #Uncat) AS DECIMAL(5,1)) AS pct_of_uncategorized
FROM #Uncat U
CROSS APPLY STRING_SPLIT(U.clean_t, ' ') S
WHERE LEN(S.value) >= 4
GROUP BY S.value
ORDER BY reviews_containing_word DESC;


-- C. Top 50 two-word phrases (both words 3+ letters)
WITH Tokens AS
(
    SELECT U.review_id, S.value AS word, S.ordinal
    FROM #Uncat U
    CROSS APPLY STRING_SPLIT(U.clean_t, ' ', 1) S
    WHERE S.value <> ''
),
Numbered AS
(
    SELECT review_id, word,
           ROW_NUMBER() OVER (PARTITION BY review_id ORDER BY ordinal) AS pos
    FROM Tokens
)
SELECT TOP 50
    W1.word + ' ' + W2.word AS phrase,
    COUNT(DISTINCT W1.review_id) AS reviews_containing_phrase
FROM Numbered W1
JOIN Numbered W2
    ON  W2.review_id = W1.review_id
    AND W2.pos       = W1.pos + 1
WHERE LEN(W1.word) >= 3 AND LEN(W2.word) >= 3
GROUP BY W1.word + ' ' + W2.word
ORDER BY reviews_containing_phrase DESC;


-- D. Order facts: uncategorized vs categorized reviews
WITH ReviewOrders AS
(
    SELECT
        B.review_id,
        CASE WHEN EXISTS (SELECT 1 FROM #CategoryMatches M WHERE M.review_id = B.review_id)
             THEN 'categorized' ELSE 'uncategorized' END AS grp,
        MAX(CASE WHEN O.order_status <> 'delivered' THEN 1 ELSE 0 END) AS not_delivered,
        MAX(CASE WHEN O.order_delivered_customer_date > O.order_estimated_delivery_date
                 THEN 1 ELSE 0 END) AS delivered_late
    FROM #BaseReviews B
    JOIN order_reviews R ON R.review_id = B.review_id
    JOIN orders O        ON O.order_id  = R.order_id
    GROUP BY B.review_id
)
SELECT
    grp,
    COUNT(*) AS reviews,
    SUM(not_delivered)  AS order_not_delivered,
    CAST(100.0 * SUM(not_delivered)  / COUNT(*) AS DECIMAL(5,1)) AS pct_not_delivered,
    SUM(delivered_late) AS order_delivered_late,
    CAST(100.0 * SUM(delivered_late) / COUNT(*) AS DECIMAL(5,1)) AS pct_delivered_late
FROM ReviewOrders
GROUP BY grp;


DROP TABLE #Uncat;
DROP TABLE #CategoryMatches;
DROP TABLE #BaseReviews;
