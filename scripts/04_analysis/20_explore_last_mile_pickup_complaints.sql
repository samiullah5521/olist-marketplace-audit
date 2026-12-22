/*
==========================================================================
 File     : 04_analysis/20_explore_last_mile_pickup_complaints.sql
 Category : Analysis (new complaint signal, Phase 2)
 Purpose  : Explore a new complaint signal, "Last-mile failure": the
            customer paid for home delivery but had to collect the parcel
            at the post office (correio / agência) or a pickup point.
            Business meaning: the service the customer paid for (delivery
            to the door) was not delivered. This is neither a freight PRICE
            problem nor a delay; it is a failure in the last step.
 When run : Read-only. Two result sets:
            1. How many reviews each pickup phrase catches (one review can
               match several phrases, so do not add the rows together),
               plus the distinct total.
            2. Every matching review with its full comment, so each phrase
               can be checked by hand before it is adopted.
 Unit     : distinct review_id (negative reviews, score 1-2, with a message)
==========================================================================
*/

SET NOCOUNT ON;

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
PhraseMatches AS
(
    SELECT B.review_id, B.t, P.phrase
    FROM BaseReviews B
    CROSS APPLY
    (
        VALUES
        ('retirar ... correio/agência',  CASE WHEN B.t LIKE '%retirar%correio%' OR B.t LIKE N'%retirar%agência%' OR B.t LIKE '%retirar%agencia%' THEN 1 ELSE 0 END),
        ('buscar ... correio/agência',   CASE WHEN B.t LIKE '%buscar%correio%'  OR B.t LIKE N'%buscar%agência%'  OR B.t LIKE '%buscar%agencia%'  THEN 1 ELSE 0 END),
        ('pegar ... correio/agência',    CASE WHEN B.t LIKE '%pegar%correio%'   OR B.t LIKE N'%pegar%agência%'   OR B.t LIKE '%pegar%agencia%'   THEN 1 ELSE 0 END),
        ('ir buscar / ir retirar',       CASE WHEN B.t LIKE '%ir buscar%'       OR B.t LIKE '%ir retirar%'       OR B.t LIKE '%ir pegar%'        THEN 1 ELSE 0 END),
        ('tive que retirar / buscar',    CASE WHEN B.t LIKE '%tive que retirar%' OR B.t LIKE '%tive que buscar%' OR B.t LIKE '%tive que pegar%'
                                                OR B.t LIKE '%tive de retirar%'  OR B.t LIKE '%tive de buscar%'  THEN 1 ELSE 0 END),
        ('deixaram no correio',          CASE WHEN B.t LIKE '%deixaram no correio%' OR B.t LIKE '%ficou no correio%' OR B.t LIKE '%deixaram na agência%' THEN 1 ELSE 0 END),
        ('retirada (pickup)',            CASE WHEN B.t LIKE '%aguardando retirada%' OR B.t LIKE '%disponível para retirada%' OR B.t LIKE '%disponivel para retirada%' THEN 1 ELSE 0 END)
    ) AS P(phrase, is_match)
    WHERE P.is_match = 1
)

-- 1. Reviews per phrase, and the distinct total
SELECT phrase, COUNT(DISTINCT review_id) AS reviews
FROM PhraseMatches
GROUP BY phrase
UNION ALL
SELECT 'TOTAL (distinct reviews)', COUNT(DISTINCT review_id)
FROM PhraseMatches
ORDER BY reviews DESC;

-- 2. Every matching review, with the phrases it matched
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
SELECT review_id, t AS comment
FROM BaseReviews
WHERE t LIKE '%retirar%correio%' OR t LIKE N'%retirar%agência%' OR t LIKE '%retirar%agencia%'
   OR t LIKE '%buscar%correio%'  OR t LIKE N'%buscar%agência%'  OR t LIKE '%buscar%agencia%'
   OR t LIKE '%pegar%correio%'   OR t LIKE N'%pegar%agência%'   OR t LIKE '%pegar%agencia%'
   OR t LIKE '%ir buscar%'       OR t LIKE '%ir retirar%'       OR t LIKE '%ir pegar%'
   OR t LIKE '%tive que retirar%' OR t LIKE '%tive que buscar%' OR t LIKE '%tive que pegar%'
   OR t LIKE '%tive de retirar%'  OR t LIKE '%tive de buscar%'
   OR t LIKE '%deixaram no correio%' OR t LIKE '%ficou no correio%' OR t LIKE N'%deixaram na agência%'
   OR t LIKE '%aguardando retirada%' OR t LIKE N'%disponível para retirada%' OR t LIKE '%disponivel para retirada%'
ORDER BY review_id;
