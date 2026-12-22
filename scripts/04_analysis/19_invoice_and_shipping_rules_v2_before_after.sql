/*
==========================================================================
 File     : 04_analysis/19_invoice_and_shipping_rules_v2_before_after.sql
 Category : Analysis (keyword rule refinement, Phase 2)
 Purpose  : Apply the fixes found while checking file 18, and compare the
            OLD rule (file 18) with the NEW rule on the same reviews:
              Invoice
                - '%nfe%' matched inside "infelizmente" and "inferior".
                  Now the short forms need spaces around them.
                - A problem phrase only counts if the invoice is also
                  mentioned (file 18 flagged 1 review with no invoice).
                - Added: "nota fiscal com o valor", "não foi emitida",
                  "nem a nf / nem a nota".
              Shipping
                - '%frete%caro%' and '%frete% alto%' replace the exact
                  phrases. All 16 extra reviews they catch were checked
                  by hand: 16/16 genuine freight-price complaints.
                  ' alto' has a space so "faltou" cannot match.
                - Bare 'taxa de entrega' removed (it flagged "paguei taxa
                  de entrega e não recebi", a non-delivery complaint).
                  Kept only when a charge or price word is next to it.
                - Added: "cobram frete", "não pagaria frete".
 When run : Read-only. Temporary table #Flags, dropped at the end.
            Result 1: OLD vs NEW counts per topic.
            Result 2: reviews that LOST the "mentions invoice" tag
                      (should all be "infelizmente"/"inferior" cases).
            Result 3: every review the NEW rule flags that the OLD did not,
                      and every review the OLD flagged that the NEW drops.
 Unit     : distinct review_id (negative reviews, score 1-2, with a message)
==========================================================================
*/

SET NOCOUNT ON;

IF OBJECT_ID('tempdb..#Flags') IS NOT NULL DROP TABLE #Flags;

WITH BaseReviews AS
(
    SELECT DISTINCT
        review_id,
        LOWER(LTRIM(RTRIM(
            REPLACE(REPLACE(review_comment_message, CHAR(13), ' '), CHAR(10), ' ')
        ))) AS t
    FROM order_reviews
    WHERE review_score IN (1, 2)
      AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
),
Step1 AS
(
    SELECT
        review_id,
        t,

        -- ---------- INVOICE: mention ----------
        CASE WHEN t LIKE '%nota fiscal%' OR t LIKE '%nota fical%'
                  OR t LIKE '% nf %' OR t LIKE '% nf.%' OR t LIKE '% nf,%'
                  OR t LIKE '%nfe%'                                   -- OLD: too short
             THEN 1 ELSE 0 END AS old_mentions_invoice,

        CASE WHEN t LIKE '%nota fiscal%' OR t LIKE '%nota fical%'
                  OR t LIKE '% nf %' OR t LIKE '% nf.%' OR t LIKE '% nf,%' OR t LIKE 'nf %'
                  OR t LIKE '% nfe %' OR t LIKE '% nfe.%' OR t LIKE '% nfe,%'
                  OR t LIKE '%nf-e%' OR t LIKE '%danfe%'
             THEN 1 ELSE 0 END AS new_mentions_invoice,

        -- ---------- INVOICE: problem phrases (OLD list, file 18) ----------
        CASE WHEN
               t LIKE N'%não emitiu a nota%'      OR t LIKE '%nao emitiu a nota%'
            OR t LIKE N'%não emitiram a nota%'    OR t LIKE '%nao emitiram a nota%'
            OR t LIKE N'%nota fiscal não foi emitida%' OR t LIKE '%nota fiscal nao foi emitida%'
            OR t LIKE N'%sem emissão da nota%'    OR t LIKE '%sem emissao da nota%'
            OR t LIKE N'%aguardando a emissão da nota%' OR t LIKE '%aguardando a emissao da nota%'
            OR t LIKE '%sem nota fiscal%'
            OR t LIKE N'%não recebi a nota%'      OR t LIKE '%nao recebi a nota%'
            OR t LIKE N'%não veio a nota%'        OR t LIKE '%nao veio a nota%'
            OR t LIKE N'%não veio nota%'          OR t LIKE '%nao veio nota%'
            OR t LIKE N'%nota fiscal não veio%'   OR t LIKE '%nota fiscal nao veio%'
            OR t LIKE '%nota fiscal errada%'      OR t LIKE '%nota fiscal incorreta%'
            OR t LIKE '%nota fiscal com erro%'    OR t LIKE '%erro na nota%'
            OR t LIKE '%nota fiscal divergente%'  OR t LIKE '%valor divergente%'
            OR t LIKE '%valor incorreto%'         OR t LIKE '%valor da nota%'
            OR t LIKE '%nota fiscal com valor%'   OR t LIKE '%nota fiscal em nome%'
            OR t LIKE '%nome na nota%'            OR t LIKE '%em nome de outra pessoa%'
        THEN 1 ELSE 0 END AS old_invoice_phrase,

        -- extra phrases added in v2
        CASE WHEN
               t LIKE '%nota fiscal com o valor%'
            OR t LIKE N'%não foi emitida%'  OR t LIKE '%nao foi emitida%'
            OR t LIKE '%nem a nf%'          OR t LIKE '%nem a nota%'
        THEN 1 ELSE 0 END AS added_invoice_phrase,

        -- ---------- SHIPPING: mention (unchanged) ----------
        CASE WHEN t LIKE '%frete%' OR t LIKE '%taxa de entrega%'
             THEN 1 ELSE 0 END AS mentions_freight,

        -- ---------- SHIPPING: problem phrases (OLD list, file 18) ----------
        CASE WHEN
               t LIKE '%frete caro%'          OR t LIKE '%frete muito caro%'
            OR t LIKE '%frete alto%'          OR t LIKE '%frete muito alto%'
            OR t LIKE '%frete abusivo%'       OR t LIKE '%frete absurdo%'
            OR t LIKE '%frete elevado%'       OR t LIKE '%frete duplicado%'
            OR t LIKE '%frete mais caro%'
            OR t LIKE '%valor do frete%alto%' OR t LIKE '%valor do frete%caro%'
            OR t LIKE '%valor do frete%absurd%'
            OR t LIKE N'%preço do frete%'     OR t LIKE '%preco do frete%'
            OR t LIKE '%custo do frete%'
            OR t LIKE N'%cobrança do frete%'  OR t LIKE '%cobranca do frete%'
            OR t LIKE '%cobraram frete%'      OR t LIKE '%cobrou frete%'
            OR t LIKE '%frete cobrado%'       OR t LIKE '%cobrado pelo frete%'
            OR t LIKE '%frete duas vezes%'    OR t LIKE '%taxa de entrega%'
            OR t LIKE N'%frete não compensa%' OR t LIKE '%frete nao compensa%'
        THEN 1 ELSE 0 END AS old_shipping_issue,

        -- ---------- SHIPPING: problem phrases (NEW list) ----------
        CASE WHEN
               t LIKE '%frete%caro%'          -- caro, cara, caros, mais caro...
            OR t LIKE '%frete% alto%'         -- space: "faltou" must not match
            OR t LIKE '%frete abusivo%'       OR t LIKE '%frete absurdo%'
            OR t LIKE '%frete elevado%'       OR t LIKE '%frete duplicado%'
            OR t LIKE '%valor do frete%absurd%'
            OR t LIKE N'%preço do frete%'     OR t LIKE '%preco do frete%'
            OR t LIKE '%custo do frete%'
            OR t LIKE N'%cobrança do frete%'  OR t LIKE '%cobranca do frete%'
            OR t LIKE '%cobraram frete%'      OR t LIKE '%cobrou frete%'
            OR t LIKE '%cobram frete%'
            OR t LIKE '%frete cobrado%'       OR t LIKE '%cobrado pelo frete%'
            OR t LIKE '%frete duas vezes%'
            OR t LIKE '%cobrar a taxa de entrega%' OR t LIKE '%cobra a taxa de entrega%'
            OR t LIKE '%taxa de entrega cara%'     OR t LIKE '%taxa de entrega alta%'
            OR t LIKE '%pagaria frete%'
            OR t LIKE N'%frete não compensa%' OR t LIKE '%frete nao compensa%'
        THEN 1 ELSE 0 END AS new_shipping_issue
    FROM BaseReviews
)
SELECT
    review_id,
    t,
    old_mentions_invoice,
    new_mentions_invoice,
    old_invoice_phrase AS old_invoice_issue,               -- OLD: phrase alone was enough
    CASE WHEN new_mentions_invoice = 1
              AND (old_invoice_phrase = 1 OR added_invoice_phrase = 1)
         THEN 1 ELSE 0 END AS new_invoice_issue,           -- NEW: mention AND phrase
    mentions_freight,
    old_shipping_issue,
    new_shipping_issue
INTO #Flags
FROM Step1;


-- Result 1: OLD vs NEW counts
SELECT 'Invoice & Documentation' AS topic,
       SUM(old_mentions_invoice) AS old_mentions,
       SUM(new_mentions_invoice) AS new_mentions,
       SUM(old_invoice_issue)    AS old_flagged,
       SUM(new_invoice_issue)    AS new_flagged
FROM #Flags
UNION ALL
SELECT 'Shipping Cost / Freight Charges',
       SUM(mentions_freight), SUM(mentions_freight),
       SUM(old_shipping_issue), SUM(new_shipping_issue)
FROM #Flags;


-- Result 2: reviews that lost the "mentions invoice" tag
SELECT review_id, t AS comment
FROM #Flags
WHERE old_mentions_invoice = 1 AND new_mentions_invoice = 0
ORDER BY review_id;


-- Result 3: what changed in the FLAGS (added by NEW / dropped by NEW)
SELECT 'Invoice'  AS topic,
       CASE WHEN new_invoice_issue = 1 THEN 'added by NEW' ELSE 'dropped by NEW' END AS change,
       review_id, t AS comment
FROM #Flags
WHERE old_invoice_issue <> new_invoice_issue
UNION ALL
SELECT 'Shipping',
       CASE WHEN new_shipping_issue = 1 THEN 'added by NEW' ELSE 'dropped by NEW' END,
       review_id, t
FROM #Flags
WHERE old_shipping_issue <> new_shipping_issue
ORDER BY topic, change, review_id;


DROP TABLE #Flags;
