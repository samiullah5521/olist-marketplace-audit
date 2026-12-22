/*
==========================================================================
 File     : 04_analysis/14_sample_reviews_per_new_complaint_category.sql
 Category : Analysis (keyword accuracy check, second round)
 Purpose  : Read 10 example reviews per new complaint category (from the
            uncategorized negative reviews) to judge whether the keywords
            find real complaints of that type.
 When run : Read-only. Returns up to 10 rows per category (category,
            sample_number, review_id, review_score, comment_text). Rows are
            ordered by review_id, so the same sample comes back on every run.
 Fixes vs. the SSMS draft:
            - Removed the dead keywords '%não veio nota%' / '%nao veio nota%'
              (see 13).
            - Renamed 'Pricing & Shipping' to 'Shipping Cost / Freight Charges'.
 Finding  : About half of the 10 'Invoice & Documentation' samples are really
            missing-item or wrong-product complaints that mention the invoice
            in passing, so the broad '%nota fiscal%' keyword is not precise.
==========================================================================
*/

WITH BaseReviews AS
(
    SELECT DISTINCT
        review_id,
        review_score,
        LOWER(LTRIM(RTRIM(review_comment_message))) AS comment_text
    FROM order_reviews
    WHERE review_score IN (1, 2)
      AND NULLIF(LTRIM(RTRIM(review_comment_message)), '') IS NOT NULL
),
UncategorizedReviews AS
(
    SELECT *
    FROM BaseReviews
    WHERE NOT
    (
        comment_text LIKE '%não recebi%'
        OR comment_text LIKE '%nao recebi%'
        OR comment_text LIKE '%não chegou%'
        OR comment_text LIKE '%nao chegou%'
        OR comment_text LIKE '%não entreg%'
        OR comment_text LIKE '%nao entreg%'
        OR comment_text LIKE '%produto não recebido%'
        OR comment_text LIKE '%produto nao recebido%'

        OR comment_text LIKE '%faltou%'
        OR comment_text LIKE '%faltando%'
        OR comment_text LIKE '%não veio%'
        OR comment_text LIKE '%nao veio%'
        OR comment_text LIKE '%item falt%'
        OR comment_text LIKE '%produto falt%'
        OR comment_text LIKE '%incompleto%'
        OR comment_text LIKE '%peça falt%'
        OR comment_text LIKE '%peca falt%'

        OR comment_text LIKE '%produto errado%'
        OR comment_text LIKE '%produto diferente%'
        OR comment_text LIKE '%recebi outro%'
        OR comment_text LIKE '%veio outro%'
        OR comment_text LIKE '%não corresponde%'
        OR comment_text LIKE '%nao corresponde%'
        OR comment_text LIKE '%modelo errado%'
        OR comment_text LIKE '%cor errada%'
        OR comment_text LIKE '%tamanho errado%'

        OR comment_text LIKE '%defeito%'
        OR comment_text LIKE '%defeituoso%'
        OR comment_text LIKE '%quebrado%'
        OR comment_text LIKE '%danificado%'
        OR comment_text LIKE '%não funciona%'
        OR comment_text LIKE '%nao funciona%'
        OR comment_text LIKE '%parou de funcionar%'
        OR comment_text LIKE '%mal funcionamento%'
        OR comment_text LIKE '%péssima qualidade%'
        OR comment_text LIKE '%pessima qualidade%'
        OR comment_text LIKE '%produto estragado%'
        OR comment_text LIKE '%má qualidade%'
        OR comment_text LIKE '%ma qualidade%'

        OR comment_text LIKE '%sem resposta%'
        OR comment_text LIKE '%não responde%'
        OR comment_text LIKE '%nao responde%'
        OR comment_text LIKE '%não consigo contato%'
        OR comment_text LIKE '%nao consigo contato%'
        OR comment_text LIKE '%péssimo atendimento%'
        OR comment_text LIKE '%pessimo atendimento%'
        OR comment_text LIKE '%não resolveram%'
        OR comment_text LIKE '%nao resolveram%'
        OR comment_text LIKE '%sem retorno%'
        OR comment_text LIKE '%não obtive retorno%'
        OR comment_text LIKE '%nao obtive retorno%'
    )
),
CategoryMatches AS
(
    SELECT
        U.review_id,
        U.review_score,
        U.comment_text,
        C.category
    FROM UncategorizedReviews U
    CROSS APPLY
    (
        VALUES
        (
            'Refund & Cancellation',
            CASE WHEN
                U.comment_text LIKE '%reembolso%'
                OR U.comment_text LIKE '%estorno%'
                OR U.comment_text LIKE '%dinheiro de volta%'
                OR U.comment_text LIKE '%cancelar pedido%'
                OR U.comment_text LIKE '%cancelamento%'
            THEN 1 ELSE 0 END
        ),
        (
            'Stock Availability',
            CASE WHEN
                U.comment_text LIKE '%sem estoque%'
                OR U.comment_text LIKE '%não tinha em estoque%'
                OR U.comment_text LIKE '%nao tinha em estoque%'
                OR U.comment_text LIKE '%indisponível%'
                OR U.comment_text LIKE '%indisponivel%'
                OR U.comment_text LIKE '%falta de estoque%'
            THEN 1 ELSE 0 END
        ),
        (
            'Misleading Product Description',
            CASE WHEN
                U.comment_text LIKE '%propaganda enganosa%'
                OR U.comment_text LIKE '%diferente do anunciado%'
                OR U.comment_text LIKE '%não condiz com anúncio%'
                OR U.comment_text LIKE '%nao condiz com anuncio%'
                OR U.comment_text LIKE '%descrição incorreta%'
                OR U.comment_text LIKE '%descricao incorreta%'
            THEN 1 ELSE 0 END
        ),
        (
            'Shipping Cost / Freight Charges',
            CASE WHEN
                U.comment_text LIKE '%frete muito caro%'
                OR U.comment_text LIKE '%frete caro%'
                OR U.comment_text LIKE '%valor do frete%'
                OR U.comment_text LIKE '%taxa de entrega%'
            THEN 1 ELSE 0 END
        ),
        (
            'Invoice & Documentation',
            CASE WHEN
                U.comment_text LIKE '%nota fiscal%'
                OR U.comment_text LIKE '%sem nota%'
                OR U.comment_text LIKE '%documentação%'
                OR U.comment_text LIKE '%documentacao%'
            THEN 1 ELSE 0 END
        ),
        (
            'Product Authenticity',
            CASE WHEN
                U.comment_text LIKE '%não é original%'
                OR U.comment_text LIKE '%nao e original%'
                OR U.comment_text LIKE '%produto falso%'
                OR U.comment_text LIKE '%réplica%'
                OR U.comment_text LIKE '%replica%'
                OR U.comment_text LIKE '%falsificado%'
            THEN 1 ELSE 0 END
        )
    ) C(category, matched)
    WHERE C.matched = 1
),
RankedReviews AS
(
    SELECT
        review_id,
        review_score,
        comment_text,
        category,
        ROW_NUMBER() OVER
        (
            PARTITION BY category
            ORDER BY review_id
        ) AS sample_number
    FROM CategoryMatches
)
SELECT
    category,
    sample_number,
    review_id,
    review_score,
    comment_text
FROM RankedReviews
WHERE sample_number <= 10
ORDER BY category, sample_number;
