/*
==========================================================================
 File     : 04_analysis/18_refine_invoice_and_shipping_rules.sql
 Category : Analysis (keyword rule refinement, Phase 2)
 Purpose  : Refine the two weakest complaint rules, Invoice & Documentation
            and Shipping Cost, following the handover rules:
              - Do not flag a review just because it mentions "nota fiscal"
                or "frete". The invoice or the freight charge itself must be
                the problem.
              - Late delivery is NOT a shipping-cost complaint.
            Each rule = MENTION words (the topic is there) + PROBLEM phrases
            (something is wrong with it).
 When run : Read-only. Uses a temporary table #Flags (dropped at the end).
            Result 1: counts per topic (mentions, flagged as complaint,
                      mentioned but not flagged).
            Result 2: up to 10 FLAGGED examples per topic   -> check false positives
            Result 3: up to 10 MENTIONED-but-NOT-flagged examples per topic
                                                             -> check missed complaints
            Examples are ordered by review_id, so every run returns the same
            rows.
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
)
SELECT
    review_id,
    t,

    -- Topic is mentioned at all
    CASE WHEN t LIKE '%nota fiscal%' OR t LIKE '%nota fical%'          -- common typo
              OR t LIKE '% nf %' OR t LIKE '% nf.%' OR t LIKE '% nf,%'
              OR t LIKE '%nfe%'
         THEN 1 ELSE 0 END AS mentions_invoice,

    -- The invoice itself is missing / wrong (phrase must describe the invoice)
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
    THEN 1 ELSE 0 END AS invoice_issue,

    -- Topic is mentioned at all
    CASE WHEN t LIKE '%frete%' OR t LIKE '%taxa de entrega%'
         THEN 1 ELSE 0 END AS mentions_freight,

    -- The freight PRICE or CHARGE is the complaint (not the delivery speed)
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
    THEN 1 ELSE 0 END AS shipping_cost_issue
INTO #Flags
FROM BaseReviews;


-- Result 1: how many reviews mention each topic, and how many the rule flags
SELECT 'Invoice & Documentation' AS topic,
       SUM(mentions_invoice) AS reviews_mentioning_topic,
       SUM(invoice_issue)    AS flagged_as_complaint,
       SUM(CASE WHEN mentions_invoice = 1 AND invoice_issue = 0 THEN 1 ELSE 0 END) AS mentioned_not_flagged
FROM #Flags
UNION ALL
SELECT 'Shipping Cost / Freight Charges',
       SUM(mentions_freight),
       SUM(shipping_cost_issue),
       SUM(CASE WHEN mentions_freight = 1 AND shipping_cost_issue = 0 THEN 1 ELSE 0 END)
FROM #Flags;


-- Result 2: FLAGGED examples (are these real complaints? -> false positives)
SELECT TOP 10 'Invoice - flagged' AS check_type, review_id, t AS comment
FROM #Flags WHERE invoice_issue = 1 ORDER BY review_id;

SELECT TOP 10 'Shipping - flagged' AS check_type, review_id, t AS comment
FROM #Flags WHERE shipping_cost_issue = 1 ORDER BY review_id;


-- Result 3: MENTIONED but NOT flagged (did the rule miss real complaints?)
SELECT TOP 10 'Invoice - missed?' AS check_type, review_id, t AS comment
FROM #Flags WHERE mentions_invoice = 1 AND invoice_issue = 0 ORDER BY review_id;

SELECT TOP 10 'Shipping - missed?' AS check_type, review_id, t AS comment
FROM #Flags WHERE mentions_freight = 1 AND shipping_cost_issue = 0 ORDER BY review_id;


DROP TABLE #Flags;
