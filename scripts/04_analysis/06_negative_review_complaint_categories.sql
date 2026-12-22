/*
==========================================================================
 File     : 04_analysis/06_negative_review_complaint_categories.sql
 Category : Analysis (negative review root causes)
 Purpose  : Group the complaints in negative reviews (score 1 or 2) into
            categories using Portuguese keywords in the comment title or
            message, to see which problems are most common.
 When run : Read-only. Looks only at negative reviews that have a comment
            or title, and returns one row with a count per category:
              delivery_issues       - entrega, atraso, correio
              missing_items_issues  - faltando, falta, incompleto
              product_issues        - produto, errado, diferente
              quality_issues        - qualidade, quebrado, danificado
              service_issues        - atendimento, resposta, contato
              refund_issues         - devolução, reembolso, dinheiro
 Note     : One review can mention several problems, so it can be counted
            in more than one category; the counts do not add up to the
            number of reviews. Keyword matching is approximate (for example
            "produto" appears in many comments).
==========================================================================
*/

SELECT
    SUM(CASE
        WHEN review_comment_message LIKE '%entrega%'
          OR review_comment_title   LIKE '%entrega%'
          OR review_comment_message LIKE '%atraso%'
          OR review_comment_title   LIKE '%atraso%'
          OR review_comment_message LIKE '%correio%'
          OR review_comment_title   LIKE '%correio%'
        THEN 1 ELSE 0
    END) AS delivery_issues,

    SUM(CASE
        WHEN review_comment_message LIKE '%faltando%'
          OR review_comment_title   LIKE '%faltando%'
          OR review_comment_message LIKE '%falta%'
          OR review_comment_title   LIKE '%falta%'
          OR review_comment_message LIKE '%incompleto%'
          OR review_comment_title   LIKE '%incompleto%'
        THEN 1 ELSE 0
    END) AS missing_items_issues,

    SUM(CASE
        WHEN review_comment_message LIKE '%produto%'
          OR review_comment_title   LIKE '%produto%'
          OR review_comment_message LIKE '%errado%'
          OR review_comment_title   LIKE '%errado%'
          OR review_comment_message LIKE '%diferente%'
          OR review_comment_title   LIKE '%diferente%'
        THEN 1 ELSE 0
    END) AS product_issues,

    SUM(CASE
        WHEN review_comment_message LIKE '%qualidade%'
          OR review_comment_title   LIKE '%qualidade%'
          OR review_comment_message LIKE '%quebrado%'
          OR review_comment_title   LIKE '%quebrado%'
          OR review_comment_message LIKE '%danificado%'
          OR review_comment_title   LIKE '%danificado%'
        THEN 1 ELSE 0
    END) AS quality_issues,

    SUM(CASE
        WHEN review_comment_message LIKE '%atendimento%'
          OR review_comment_title   LIKE '%atendimento%'
          OR review_comment_message LIKE '%resposta%'
          OR review_comment_title   LIKE '%resposta%'
          OR review_comment_message LIKE '%contato%'
          OR review_comment_title   LIKE '%contato%'
        THEN 1 ELSE 0
    END) AS service_issues,

    SUM(CASE
        WHEN review_comment_message LIKE N'%devolução%'
          OR review_comment_title   LIKE N'%devolução%'
          OR review_comment_message LIKE '%reembolso%'
          OR review_comment_title   LIKE '%reembolso%'
          OR review_comment_message LIKE '%dinheiro%'
          OR review_comment_title   LIKE '%dinheiro%'
        THEN 1 ELSE 0
    END) AS refund_issues

FROM order_reviews
WHERE review_score IN (1, 2)
  AND (
      NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
      OR NULLIF(LTRIM(RTRIM(review_comment_title)), '') IS NOT NULL
  );
