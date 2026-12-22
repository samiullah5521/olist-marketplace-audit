/*
==========================================================================
 File     : 04_analysis/07_sample_undelivered_order_complaints.sql
 Category : Analysis (delivery failures)
 Purpose  : Read negative reviews where the customer says the order never
            arrived, to confirm that "not received" is a real complaint
            type and see how customers describe it.
 When run : Read-only. Returns 20 random negative reviews (score 1 or 2)
            whose title or message contains "nao recebi", "nao chegou",
            "nao entregue", "produto nao recebido" or "nao foi entregue".
            ORDER BY NEWID() gives a different sample on each run.
 Matching : The columns are compared with COLLATE Latin1_General_CI_AI
            (case- and accent-insensitive), so "não recebi", "nao recebi"
            and "NÃO RECEBI" all match. The search phrases are written
            without accents for that reason.
==========================================================================
*/

SELECT TOP 20
    review_score,
    review_comment_title,
    review_comment_message
FROM order_reviews
CROSS APPLY (
    SELECT
        ISNULL(review_comment_title, '')   COLLATE Latin1_General_CI_AI AS title_ai,
        ISNULL(review_comment_message, '') COLLATE Latin1_General_CI_AI AS message_ai
) AS t
WHERE review_score IN (1, 2)
  AND (
         t.message_ai LIKE '%nao recebi%'           OR t.title_ai LIKE '%nao recebi%'
      OR t.message_ai LIKE '%nao chegou%'           OR t.title_ai LIKE '%nao chegou%'
      OR t.message_ai LIKE '%nao entregue%'         OR t.title_ai LIKE '%nao entregue%'
      OR t.message_ai LIKE '%produto nao recebido%' OR t.title_ai LIKE '%produto nao recebido%'
      OR t.message_ai LIKE '%nao foi entregue%'     OR t.title_ai LIKE '%nao foi entregue%'
  )
ORDER BY NEWID();
