/*
==========================================================================
 File     : 04_analysis/09_sample_reviews_per_complaint_category.sql
 Category : Analysis (keyword accuracy check)
 Purpose  : Pull a random sample of 30 negative reviews (score 1 or 2) for
            each complaint type, using the refined keyword lists (accented
            and unaccented spellings). Reading each sample shows how many
            matches are real complaints of that type (genuine) and how many
            are false positives. Those manual counts are typed into
            10_complaint_category_validation_report.sql.
 When run : Read-only. Five result sets of 30 random rows each
            (review_id, review_score, review_comment_message):
              1. non-delivery     2. missing items     3. wrong product
              4. product quality  5. customer service
            ORDER BY NEWID() gives a different sample on each run.
 Notes    : - Only the message is searched, not the title.
            - LOWER() has no effect here: the column collation
              (SQL_Latin1_General_CP1_CI_AS) is already case-insensitive.
              It is accent-sensitive, which is why both spellings are listed.
==========================================================================
*/

-- 1. Non-delivery
SELECT TOP 30
    review_id,
    review_score,
    review_comment_message
FROM order_reviews
WHERE review_score IN (1, 2)
  AND (
       LOWER(review_comment_message) LIKE N'%não recebi%'
    OR LOWER(review_comment_message) LIKE '%nao recebi%'
    OR LOWER(review_comment_message) LIKE N'%não chegou%'
    OR LOWER(review_comment_message) LIKE '%nao chegou%'
    OR LOWER(review_comment_message) LIKE N'%não entreg%'
    OR LOWER(review_comment_message) LIKE '%nao entreg%'
    OR LOWER(review_comment_message) LIKE N'%produto não recebido%'
    OR LOWER(review_comment_message) LIKE '%produto nao recebido%'
  )
ORDER BY NEWID();


-- 2. Missing items
SELECT TOP 30
    review_id,
    review_score,
    review_comment_message
FROM order_reviews
WHERE review_score IN (1, 2)
  AND review_comment_message IS NOT NULL
  AND (
       LOWER(review_comment_message) LIKE '%faltou%'
    OR LOWER(review_comment_message) LIKE '%faltando%'
    OR LOWER(review_comment_message) LIKE N'%não veio%'
    OR LOWER(review_comment_message) LIKE '%nao veio%'
    OR LOWER(review_comment_message) LIKE '%item falt%'
    OR LOWER(review_comment_message) LIKE '%produto falt%'
    OR LOWER(review_comment_message) LIKE '%incompleto%'
    OR LOWER(review_comment_message) LIKE N'%peça falt%'
    OR LOWER(review_comment_message) LIKE '%peca falt%'
  )
ORDER BY NEWID();


-- 3. Wrong product
SELECT TOP 30
    review_id,
    review_score,
    review_comment_message
FROM order_reviews
WHERE review_score IN (1, 2)
  AND review_comment_message IS NOT NULL
  AND (
       LOWER(review_comment_message) LIKE '%produto errado%'
    OR LOWER(review_comment_message) LIKE '%produto diferente%'
    OR LOWER(review_comment_message) LIKE '%recebi outro%'
    OR LOWER(review_comment_message) LIKE '%veio outro%'
    OR LOWER(review_comment_message) LIKE N'%não corresponde%'
    OR LOWER(review_comment_message) LIKE '%nao corresponde%'
    OR LOWER(review_comment_message) LIKE '%modelo errado%'
    OR LOWER(review_comment_message) LIKE '%cor errada%'
    OR LOWER(review_comment_message) LIKE '%tamanho errado%'
  )
ORDER BY NEWID();


-- 4. Product quality
SELECT TOP 30
    review_id,
    review_score,
    review_comment_message
FROM order_reviews
WHERE review_score IN (1, 2)
  AND review_comment_message IS NOT NULL
  AND (
       LOWER(review_comment_message) LIKE '%defeito%'
    OR LOWER(review_comment_message) LIKE '%defeituoso%'
    OR LOWER(review_comment_message) LIKE '%quebrado%'
    OR LOWER(review_comment_message) LIKE '%danificado%'
    OR LOWER(review_comment_message) LIKE N'%não funciona%'
    OR LOWER(review_comment_message) LIKE '%nao funciona%'
    OR LOWER(review_comment_message) LIKE '%parou de funcionar%'
    OR LOWER(review_comment_message) LIKE '%mal funcionamento%'
    OR LOWER(review_comment_message) LIKE N'%péssima qualidade%'
    OR LOWER(review_comment_message) LIKE '%pessima qualidade%'
    OR LOWER(review_comment_message) LIKE '%produto estragado%'
    OR LOWER(review_comment_message) LIKE N'%má qualidade%'
    OR LOWER(review_comment_message) LIKE '%ma qualidade%'
  )
ORDER BY NEWID();


-- 5. Customer service
SELECT TOP 30
    review_id,
    review_score,
    review_comment_message
FROM order_reviews
WHERE review_score IN (1, 2)
  AND review_comment_message IS NOT NULL
  AND (
       LOWER(review_comment_message) LIKE '%sem resposta%'
    OR LOWER(review_comment_message) LIKE N'%não responde%'
    OR LOWER(review_comment_message) LIKE '%nao responde%'
    OR LOWER(review_comment_message) LIKE N'%não consigo contato%'
    OR LOWER(review_comment_message) LIKE '%nao consigo contato%'
    OR LOWER(review_comment_message) LIKE N'%péssimo atendimento%'
    OR LOWER(review_comment_message) LIKE '%pessimo atendimento%'
    OR LOWER(review_comment_message) LIKE N'%não resolveram%'
    OR LOWER(review_comment_message) LIKE '%nao resolveram%'
    OR LOWER(review_comment_message) LIKE '%sem retorno%'
    OR LOWER(review_comment_message) LIKE N'%não obtive retorno%'
    OR LOWER(review_comment_message) LIKE '%nao obtive retorno%'
  )
ORDER BY NEWID();
