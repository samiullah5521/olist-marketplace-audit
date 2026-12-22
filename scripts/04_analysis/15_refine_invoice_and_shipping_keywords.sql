/*
==========================================================================
 File     : 04_analysis/15_refine_invoice_and_shipping_keywords.sql
 Category : Analysis (keyword refinement)
 Purpose  : Replace the broad invoice and shipping keywords with specific
            phrases, and read up to 20 examples per category to confirm the
            refined phrases find genuine complaints.
 When run : Read-only. Returns up to 20 rows each for 'Invoice &
            Documentation' and 'Shipping Cost / Freight Charges' (category,
            sample_number, review_id, review_score, comment_text), ordered by
            review_id so the same sample comes back on every run.
 Fix vs. the SSMS draft:
            - Removed '%não recebi a nota fiscal%' / '%nao recebi a nota fiscal%':
              any comment with "não recebi" is already caught by Non-delivery,
              so these keywords could never match here.
 Note     : The refined invoice list currently finds only 6 reviews (the
            broad list found 180): much more precise, but it misses many
            genuine invoice complaints. Final counts are in 16.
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
      AND review_comment_message IS NOT NULL
      AND LTRIM(RTRIM(review_comment_message)) <> ''
),

UncategorizedReviews AS
(
    SELECT *
    FROM BaseReviews
    WHERE NOT
    (
        -- Original Category 1: Non-delivery
        comment_text LIKE '%não recebi%'
        OR comment_text LIKE '%nao recebi%'
        OR comment_text LIKE '%não chegou%'
        OR comment_text LIKE '%nao chegou%'
        OR comment_text LIKE '%não entreg%'
        OR comment_text LIKE '%nao entreg%'
        OR comment_text LIKE '%produto não recebido%'
        OR comment_text LIKE '%produto nao recebido%'

        -- Original Category 2: Missing Items
        OR comment_text LIKE '%faltou%'
        OR comment_text LIKE '%faltando%'
        OR comment_text LIKE '%não veio%'
        OR comment_text LIKE '%nao veio%'
        OR comment_text LIKE '%item falt%'
        OR comment_text LIKE '%produto falt%'
        OR comment_text LIKE '%incompleto%'
        OR comment_text LIKE '%peça falt%'
        OR comment_text LIKE '%peca falt%'

        -- Original Category 3: Wrong Product
        OR comment_text LIKE '%produto errado%'
        OR comment_text LIKE '%produto diferente%'
        OR comment_text LIKE '%recebi outro%'
        OR comment_text LIKE '%veio outro%'
        OR comment_text LIKE '%não corresponde%'
        OR comment_text LIKE '%nao corresponde%'
        OR comment_text LIKE '%modelo errado%'
        OR comment_text LIKE '%cor errada%'
        OR comment_text LIKE '%tamanho errado%'

        -- Original Category 4: Product Quality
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

        -- Original Category 5: Customer Service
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
            'Invoice & Documentation',
            CASE WHEN
                U.comment_text LIKE '%nota fiscal incorreta%'
                OR U.comment_text LIKE '%nota fiscal errada%'
                OR U.comment_text LIKE '%valor da nota fiscal%'
                OR U.comment_text LIKE '%nota fiscal com valor%'
                OR U.comment_text LIKE '%não emitiu a nota fiscal%'
                OR U.comment_text LIKE '%nao emitiu a nota fiscal%'
                OR U.comment_text LIKE '%sem emissão da nota fiscal%'
                OR U.comment_text LIKE '%sem emissao da nota fiscal%'
                OR U.comment_text LIKE '%nota fiscal em nome%'
                OR U.comment_text LIKE '%nome na nota fiscal%'
                OR U.comment_text LIKE '%nota fiscal não foi emitida%'
                OR U.comment_text LIKE '%nota fiscal nao foi emitida%'
                OR U.comment_text LIKE '%nota fiscal com erro%'
                OR U.comment_text LIKE '%erro na nota fiscal%'
                THEN 1 ELSE 0 END
        ),
        (
            'Shipping Cost / Freight Charges',
            CASE WHEN
                U.comment_text LIKE '%frete caro%'
                OR U.comment_text LIKE '%frete muito caro%'
                OR U.comment_text LIKE '%frete abusivo%'
                OR U.comment_text LIKE '%valor do frete%'
                OR U.comment_text LIKE '%preço do frete%'
                OR U.comment_text LIKE '%preco do frete%'
                OR U.comment_text LIKE '%custo do frete%'
                OR U.comment_text LIKE '%frete elevado%'
                OR U.comment_text LIKE '%taxa de entrega%'
                OR U.comment_text LIKE '%cobrança do frete%'
                OR U.comment_text LIKE '%cobranca do frete%'
                OR U.comment_text LIKE '%cobrou frete%'
                OR U.comment_text LIKE '%cobrado pelo frete%'
                OR U.comment_text LIKE '%paguei pelo frete%'
                OR U.comment_text LIKE '%frete não compensa%'
                OR U.comment_text LIKE '%frete nao compensa%'
                THEN 1 ELSE 0 END
        )
    ) C(category, is_match)
    WHERE C.is_match = 1
),

RankedSamples AS
(
    SELECT
        category,
        review_id,
        review_score,
        comment_text,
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
FROM RankedSamples
WHERE sample_number <= 20
ORDER BY category, sample_number;
