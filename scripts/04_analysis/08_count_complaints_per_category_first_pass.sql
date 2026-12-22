/*
==========================================================================
 File     : 04_analysis/08_count_complaints_per_category_first_pass.sql
 Category : Analysis (negative review root causes, first pass)
 Purpose  : First, more specific keyword count per complaint type, replacing
            the very broad keywords of 06_negative_review_complaint_categories.sql
            (for example "produto" alone). Each query counts negative reviews
            (score 1 or 2) whose title OR message contains one of the
            Portuguese phrases for that complaint type.
 When run : Read-only. Five separate result sets, one number each:
              1. missing_items_issues
              2. non_delivery_issues
              3. wrong_product_issues
              4. product_quality_issues
              5. customer_service_issues
 Notes    : - The keywords are accent-sensitive ("não recebi" does not
              match "nao recebi"); the refined version in
              10_complaint_category_validation_report.sql adds the
              unaccented spellings.
            - "%falta%" also matches "falta de ..." ("lack of ..."), e.g.
              "falta de respeito", which is not a missing item.
            - Counts are review rows. One review text can be linked to more
              than one order, so a few reviews are counted more than once.
==========================================================================
*/

-- 1. Missing items
SELECT
    COUNT(CASE
        WHEN
            review_comment_message LIKE '%falta%'
            OR review_comment_title LIKE '%falta%'

            OR review_comment_message LIKE '%faltou%'
            OR review_comment_title LIKE '%faltou%'

            OR review_comment_message LIKE N'%não recebi todos%'
            OR review_comment_title LIKE N'%não recebi todos%'

            OR review_comment_message LIKE '%quantidade incorreta%'
            OR review_comment_title LIKE '%quantidade incorreta%'

            OR review_comment_message LIKE N'%só entregaram%'
            OR review_comment_title LIKE N'%só entregaram%'

            OR review_comment_message LIKE N'%não recebi a quantidade%'
            OR review_comment_title LIKE N'%não recebi a quantidade%'

        THEN 1
    END) AS missing_items_issues
FROM order_reviews
WHERE review_score IN (1, 2);


-- 2. Order not delivered
SELECT
    COUNT(CASE
        WHEN
            review_comment_message LIKE N'%não recebi%'
            OR review_comment_title LIKE N'%não recebi%'

            OR review_comment_message LIKE N'%não chegou%'
            OR review_comment_title LIKE N'%não chegou%'

            OR review_comment_message LIKE N'%não entregue%'
            OR review_comment_title LIKE N'%não entregue%'

            OR review_comment_message LIKE N'%produto não recebido%'
            OR review_comment_title LIKE N'%produto não recebido%'

            OR review_comment_message LIKE N'%não foi entregue%'
            OR review_comment_title LIKE N'%não foi entregue%'

        THEN 1
    END) AS non_delivery_issues
FROM order_reviews
WHERE review_score IN (1, 2);


-- 3. Wrong product received
SELECT
    COUNT(CASE
        WHEN
            review_comment_message LIKE '%produto errado%'
            OR review_comment_title LIKE '%produto errado%'

            OR review_comment_message LIKE '%produto diferente%'
            OR review_comment_title LIKE '%produto diferente%'

            OR review_comment_message LIKE '%recebi outro produto%'
            OR review_comment_title LIKE '%recebi outro produto%'

            OR review_comment_message LIKE '%produto divergente%'
            OR review_comment_title LIKE '%produto divergente%'

            OR review_comment_message LIKE '%diferente do anunciado%'
            OR review_comment_title LIKE '%diferente do anunciado%'

        THEN 1
    END) AS wrong_product_issues
FROM order_reviews
WHERE review_score IN (1, 2);


-- 4. Product quality / defects
SELECT
    COUNT(CASE
        WHEN
            review_comment_message LIKE '%defeito%'
            OR review_comment_title LIKE '%defeito%'

            OR review_comment_message LIKE '%quebrado%'
            OR review_comment_title LIKE '%quebrado%'

            OR review_comment_message LIKE '%danificado%'
            OR review_comment_title LIKE '%danificado%'

            OR review_comment_message LIKE N'%não funciona%'
            OR review_comment_title LIKE N'%não funciona%'

            OR review_comment_message LIKE '%parou de funcionar%'
            OR review_comment_title LIKE '%parou de funcionar%'

            OR review_comment_message LIKE N'%má qualidade%'
            OR review_comment_title LIKE N'%má qualidade%'

        THEN 1
    END) AS product_quality_issues
FROM order_reviews
WHERE review_score IN (1, 2);


-- 5. Customer service
SELECT
    COUNT(*) AS customer_service_issues
FROM order_reviews
WHERE review_score IN (1, 2)
AND (
    review_comment_message LIKE N'%não respondem%'
    OR review_comment_title LIKE N'%não respondem%'

    OR review_comment_message LIKE '%sem resposta%'
    OR review_comment_title LIKE '%sem resposta%'

    OR review_comment_message LIKE N'%não obtive resposta%'
    OR review_comment_title LIKE N'%não obtive resposta%'

    OR review_comment_message LIKE '%atendimento%'
    OR review_comment_title LIKE '%atendimento%'

    OR review_comment_message LIKE N'%não resolveram%'
    OR review_comment_title LIKE N'%não resolveram%'

    OR review_comment_message LIKE '%suporte%'
    OR review_comment_title LIKE '%suporte%'
);
