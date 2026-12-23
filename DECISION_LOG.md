# Decision log: Olist e-commerce analytics

What changed, why, what was tested, and what is still uncertain. Newest entries at the bottom.

## Phase 1: data model and data quality

| Date | Decision | Why | Tested / evidence |
|---|---|---|---|
| 2026-12-12 | Added a UNIQUE constraint on `orders.order_id` and 5 foreign keys (items, payments, reviews → orders; items → products, sellers) | The `orders` primary key is (order_id, customer_id), so other tables could not reference `order_id` alone | No duplicate `order_id`s and no orphan rows, checked before adding them |
| 2026-12-12 | Loaded `customers` from CSV and added the foreign key orders → customers | The table was missing; it is needed for customer, RFM and cohort analysis | 99,441 rows loaded; every order has a matching customer |
| 2026-12-12 | Built `geolocation_zip` (one row per ZIP) instead of making the geolocation ZIP a primary key | The geolocation table repeats each ZIP (1,000,163 rows, 19,015 ZIPs) | 207 ZIPs used by customers or sellers have no coordinates (stored as NULL) |
| 2026-12-14 | `order_reviews` grain: one row per (review_id, order_id). A review_id can repeat across orders | 99,224 rows but 98,410 distinct review_ids | Validation scripts 03_validation/01–05 |

## Phase 2: reviews and complaint classification

| Date | Decision | Why | Tested / evidence |
|---|---|---|---|
| 2026-12-16 | **Multi-label** classification: one review can belong to several complaint categories | Many reviews describe several real problems (e.g. late and incomplete) | 747 reviews are in more than one category; never add the category counts together |
| 2026-12-16 | Count distinct `review_id` for complaint metrics; replace line breaks with spaces before matching | Avoids double counting reviews linked to several orders; phrases split across lines still match | File 17 |
| 2026-12-16 | Accent handling: list both spellings (não / nao) | The column collation (SQL_Latin1_General_CP1_CI_AS) is case-insensitive but accent-sensitive | "não recebi" alone missed about 256 reviews written "nao recebi" |
| 2026-12-16 | Removed dead keywords ("não veio nota", "não recebi a nota fiscal") from the second-round queries | Earlier categories (Missing Items, Non-delivery) already catch these comments, so these keywords could never match | Counts unchanged after removal (files 13–15) |
| 2026-12-16 | **User approved:** added the **Late Delivery** category, partial-delivery phrases in Missing Items, and "veio errado" phrases in Wrong Product (v2, file 17) | These were the largest complaint types left uncategorized | Samples: "atras" 15/15 genuine, partial delivery 15/15, "veio errado" 14/15; "demora" counts only with a delivery word. Uncategorized fell from 58.3% to 47.3% |
| 2026-12-16 | Product Quality: `'%ma qualidade%'` → `'% ma qualidade%'`; dropped the redundant `'%defeituoso%'` | It matched "ótima qualidade" and "uma qualidade" | About 11 false positives removed |

| 2026-12-17 | Invoice mention: `'%nfe%'` → word-safe forms (`'% nfe %'`, `'%nf-e%'`, `'%danfe%'`) | `'%nfe%'` matched inside "i**nfe**lizmente" and "i**nfe**rior" | Seen in file 18 "missed?" rows 1, 5, 7, 8 |
| 2026-12-17 | Invoice problem counts only if the invoice is also mentioned | File 18: 32 flagged + 499 not flagged = 531 ≠ 530 mentions, so 1 review was flagged with no invoice in it | File 19 |
| 2026-12-17 | Shipping: `'%frete%caro%'` and `'%frete% alto%'` replace the exact phrases | Exact phrases missed "o frete **foi** muito caro", "o frete **é** caro" | Every extra match checked: 16/16 genuine (37 total, up from 21). A full check, not a sample |
| 2026-12-17 | Shipping: removed the bare `'taxa de entrega'` as a problem phrase | It flagged "paguei taxa de entrega e não recebi" (a non-delivery complaint) | File 18 flagged row 10 |

| 2026-12-18 | Invoice mention fix confirmed: 530 → 297 reviews (233 were substring hits: "infelizmente", "inferior", "confere", "confecção", "enferrujado") | Only 1 of the 233 was a real invoice mention ("…na nfe" at the very end), so `'% nfe'` (end of text) was added | File 19 result 2 |
| 2026-12-18 | Invoice: "não veio nota" counts as a mention | The stricter v2 rule dropped "…só veio 01 unidade e não veio nota" | File 19 result 3 |
| 2026-12-18 | Invoice: 12 reviews gained, all genuine; most say "nem a nota fiscal foi emitida" a month after purchase | Missing invoice = seller has not dispatched the order | File 19 result 3 |
| 2026-12-18 | Shipping: 15 gained (all genuine), 6 lost. Lost: 3 non-delivery, 2 pickup (now Last-mile), 1 real ("taxa de entrega poderia ser mais em conta"), fixed with `'%mais em conta%'` | Every changed row read | File 19 result 3 |
| 2026-12-18 | **User decided:** new category **Last-mile Failure** (paid for delivery, had to collect at the post office) | Neither a price issue nor a delay: the paid service was not delivered, and the carrier needs a different fix | File 20: 111 matches, 1 false ("tive que pegar estorno") removed, about 1 ambiguous. Final: 110 |
| 2026-12-18 | v3 classification (file 21): 13 categories | Combines everything above | Uncategorized 47.3% → 46.5% (5,091 → 4,999); 802 reviews in more than one category |

| 2026-12-18 | **Phase 2 NOT closed:** the uncategorized 46.5% hides real complaints | File 22: 64% of uncategorized comments are 11+ words (not vague). Top phrases: "foi entregue" 518, "não foi" 443, "estou aguardando" 146, "até agora" 123, "totalmente diferente" 46. Order data: 714 uncategorized reviews (14.3%) belong to orders never delivered, and 1,142 (22.8%) to late orders | Next: fix the "não **foi** entregue" adjacency gap and the waiting phrases, then recheck |
| 2026-12-18 | File 23 tested 60 candidate keywords before v4 | Each candidate judged by gain, 4 read examples, and an order-data check against the v3 category benchmarks | Upper bound if all adopted: 1,687 of 4,999 uncategorized caught; 1,193 of the 3,312 leftovers have a late or undelivered order |
| 2026-12-18 | Text checked against facts: "não foi entregue" (315 new) has the same order profile as the Non-delivery category (21.9% not delivered / 48.4% late vs 23.2% / 49.4%) | Order data confirms the text match | File 23 A and B |
| 2026-12-18 | Finding: only 23% of Non-delivery reviews are on orders that were never delivered; 49% were delivered late | Customers review before the parcel arrives, so "not received" is mostly a delay at review time | File 23 B |
| 2026-12-18 | Rejected as too broad: "ainda não", "estou aguardando", "estou esperando", "até agora não", "% falta %", "recebi um", "outro produto", "entrar em contato", "não consigo" | Read examples matched "ainda não usei", "falta de respeito", "aguardando retorno" and similar | File 23 C. "%riscad%" also matches "arriscado" (substring again) |
| 2026-12-18 | Troca / devolução is the customer's ACTION, not the CAUSE | Examples show the cause is a wrong, missing or damaged item; it may become a separate "return requested" flag, not a complaint category | File 23 C |
| 2026-12-18 | v4 classification (file 24): v3 + the keywords that passed file 23 | Only keywords with good read examples and a matching order-data profile were added; "comprei dois/duas/2" counts only with a partial word (só, apenas, um...) | Uncategorized 46.5% → 38.8% (4,999 → 4,170). Non-delivery 2,568 → 3,130, Quality 648 → 872, Missing 1,290 → 1,408, Service 147 → 248, Wrong 375 → 450, Misleading 54 → 78 |
| 2026-12-18 | Added a fact-based delivery signal (order not delivered, or delivered after the estimated date), kept separate from the text categories | It shows delivery problems the comment does not name in words we can match | Text + order problem 27.7%, text only 33.6%, **order problem only 13.8% (1,482: 594 never delivered, 888 late)**, neither 25.0% (2,688) |
| 2026-12-18 | Limitation: the 25% "neither" group is not just vague comments | About 12 of 15 read examples are real complaints in phrasings no keyword covers ("veio da ford ranger ao invés da frontier", "somente recebi uma delas", "sem os parafusos") | Keyword gains are shrinking (58.3% → 47.3% → 46.5% → 38.8%); report category counts as a lower bound |
| 2026-12-18 | Validation before the write-up: one row per review (10,758 = 10,758 distinct); 14,396 negative = 10,758 with text + 3,638 without; only 8 delivered orders lack a delivery date | Data-validation checklist (grain, joins, totals, edge cases) | Assessment: share with caveats (counts are a lower bound) |
| 2026-12-18 | Timing check confirms the "not received = late" insight: of 3,170 Non-delivery review–order pairs, 730 were never delivered, **1,440 were delivered after the review was written**, and 1,000 before it | 59% of the delivered ones were reviewed before arrival, against 27% for all negative reviews | The 1,000 "delivered but not received" pairs are a Phase 4 hypothesis (false delivery scans?) |
| 2026-12-18 | **Phase 2 closed.** Findings written to `findings/phase2_negative_review_complaints.md` | v4 explains 75% of negative reviews with a comment (text + order data) | Next: Phase 3 (Revenue) |

## Phase 3: Revenue and sales

| Date | Decision / finding | Why | Evidence |
|---|---|---|---|
| 2026-12-19 | Items and payments must be summed per order SEPARATELY before joining | Joining order_items to order_payments directly multiplies rows (3 items × 2 payments = 6 rows) | File 25 |
| 2026-12-19 | Items and payments agree: **98,089 of 98,665 orders match to the cent**; 576 differ by 2,870 BRL in total (0.02%) | 367 paid more (avg +8.37, possibly card installment interest: hypothesis, not tested), 209 paid less (avg −0.96) | File 25 D, D2 (rerun with exact cents; the first run's 0.01 tolerance hid 124 one-cent differences) |
| 2026-12-19 | 775 orders have payment records but no items (mostly "unavailable" 603 and "canceled" 164), about 165k BRL of payment records. **Correction:** an earlier note said this money "was taken"; payment records show what was charged at checkout, not settled money, and the data has no refund or chargeback table | This is why recorded payments (16.01M) exceed order value (15.84M). Of canceled orders with payments, 484 of 625 were approved and 75 reached the carrier; all 609 unavailable were approved, none shipped | File 25 C, E, G |
| 2026-12-19 | Incomplete months: 2016-09 (4 orders), 2016-10 (324), **2016-11 has no orders**, 2016-12 (1), 2018-09 (16), 2018-10 (4) | Including them would distort trends | File 25 F. Proposed trend window: 2017-01 to 2018-08 (20 full months) |
| 2026-12-19 | **Proposed, waiting for the user:** revenue = SUM(order_items.price) for orders not canceled or unavailable; freight reported separately; delivered-only as a check | Items carry product, seller and category, so they can be broken down; payments cannot. Excluding only canceled/unavailable keeps recent in-transit orders, which a delivered-only rule would drop | File 25 E: 13.49M product + 2.24M freight (98,207 orders) |
| 2026-12-19 | Money columns are FLOAT with single-precision noise (58.9 is stored as 58.900001525878906): 56,563 prices, 6,744 freights and 69,839 payments are not exact cents | Each value is rounded to 2 decimals and cast to DECIMAL(12,2) once, at row level, before any sum. Fixing the table columns permanently (ALTER to DECIMAL) is a schema change that needs the user's OK | File 25 P (review point 4) |
| 2026-12-19 | Missing price or freight is never replaced with zero; it gets its own reconciliation bucket | A NULL would make price + freight NULL and silently drop the order from a bucket. The data has 0 NULL prices and 0 NULL freights today, so no result changed | File 25 A, D (review point 1) |
| 2026-12-19 | **Metric names fixed:** Product GMV = SUM(price); Freight charged = SUM(freight_value), reported separately; Order value = both; Payments recorded = SUM(payment_value), not settled money | "GMV" can include or exclude shipping depending on the company, so the project states its choice. None is Olist's own revenue (commission is not in the data) or profit | File 25 header (review point 3) |
| 2026-12-19 | File 25 section F is a time-coverage check (orders per month), not a revenue trend | The revenue trend comes in the next file | Review point 5 |
| 2026-12-20 | **User approved:** main revenue metric = **Product GMV** (SUM(price) as exact DECIMAL cents), orders not canceled or unavailable, purchases from Jan 2017 to Aug 2018 | Replaces the "proposed" entry of 2026-12-19. Freight is reported separately | User decision |
| 2026-12-20 | Monthly trend check: the 20-month window holds 97,905 orders and 13,449,529.68 BRL; with 294 orders / 44,871.06 BRL outside it, that equals file 25's 13,494,400.74 | The totals reconcile to the cent (8 orders with no items explain 98,207 vs 98,199) | File 26 + check query |
| 2026-12-20 | Finding: Jan–Aug 2018 Product GMV +138.3% vs Jan–Aug 2017; orders +137.3%; average order GMV +0.4% | Growth came from MORE orders, not bigger baskets | File 26 B, C |
| 2026-12-20 | Finding: Black Friday, 24 Nov 2017: 1,166 orders and 152,654 BRL in one day (about 5× a normal day in 2018); Nov 2017 GMV +52% month on month, Dec −26% | One-day promotional peak | File 26 A, D |
| 2026-12-20 | Observations to test, not conclusions: (1) GMV plateaued after Apr–May 2018 (about 993k) to 849–878k in Jun–Aug; (2) freight rose from 14–16% of GMV in 2017 to 17–18% in mid-2018; (3) several top days are in early-to-mid May 2018 (around Mother's Day in Brazil, 13 May) | The public dataset is a sample and may not reflect the full business; the plateau could be real or come from the extraction | File 26 A, D; freight goes to Phase 4/7 |
| 2026-12-20 | Category names: English from the translation table (column2); 2 categories without a translation keep the Portuguese name; products with no category = 'unknown' | The translation table's first row is the CSV header stored as data (harmless: it joins to nothing) | File 27 |
| 2026-12-20 | Findings: 18 of 74 categories make 80% of GMV; SP = 38.3% of GMV (SP+RJ+MG 63.4%); Monday is the best day, Saturday the weakest (−32%); 73% of orders between 12:00 and 23:59; watches_gifts share 12.6% on the May peak days vs 9.3% in April | File 27 totals match file 26 (97,905 orders, 13,449,529.68) | File 27 |
| 2026-12-20 | **Phase 3 review (pasted 7-point critique), file 27 updated:** added an 'Others' row (54 categories, 15.9%), growth decomposition (BRL added, items, orders, avg price), top 1/5/10 share (9.3/39.9/62.4%), equal 10-day peak check (+39% per day vs 7-16 Apr; watches_gifts 2.3x; NOT seen on the same 2017 dates), calendar-based weekday averages (6 zero-order dates, all at the data edges; ranking unchanged), and a note that time of day is not conversion | All 7 points were valid. Changed conclusions: perfumery lags on price (-26%), not demand; biggest money added = health_beauty and watches_gifts, not the fastest % growers; the May gift peak may be a 2018 campaign. Section A first ran for minutes (ranked CTE joined back to items); fixed with a #CatRank temp table | File 27 A, A2, B, C2, E |
| 2026-12-20 | **Phase 3 closed.** Findings: `findings/phase3_revenue_and_sales.md` | The user asked to finish the project faster without skipping topics | Next: Phase 4 (Delivery) |

## Phase 4: Delivery and sellers

| Date | Decision / finding | Why | Evidence |
|---|---|---|---|
| 2026-12-20 | Project reframed as a client job: "E-commerce Marketplace Performance Audit: Sales, Delivery and Customer Retention". A seller scorecard was added inside Phase 4 | Matches what Upwork e-commerce clients ask for; no phase removed | User request |
| 2026-12-20 | **Late = delivery DATE after estimated DATE** (6,531 late of 96,203). Phase 2 compared full timestamps (7,822), which counts delivery on the promised day as late | The estimate is stored at 00:00, so the date rule is fairer | File 28 P |
| 2026-12-20 | Order review score = average of the order's reviews; negative = <= 2 | Some orders have more than one review | File 28 |
| 2026-12-20 | Findings: median 10.2 days vs 24.3 promised; 6.8% late; late + never delivered = 8.3% of orders but 38.8% of negative reviews; 1-3 days late already 32% negative; 72% of late orders had the seller on time; worst months Nov 2017, Feb-Mar 2018; North-East and RJ most late | Correlation, not proven cause | File 28 A-G |
| 2026-12-20 | 165 orders have carrier date before purchase date; excluded from stage times only | Impossible dates | File 28 P, B |
| 2026-12-20 | Phase 3 hypothesis (freight puts off cheap orders far away) is **consistent**: freight 13.9% of GMV in SP vs 20-28% in N/NE; orders under 50 BRL 33% in SP vs about 16-26% far away | Consistent, not proven | File 28 D |
| 2026-12-20 | Seller tiers (30+ orders): Problem = late >= 15% or review < 3.8; Watch = late >= 10% or review < 4.0. Problem: 74 sellers, 6.8% of GMV, 14.7% of negative reviews. Multi-seller orders (1,272) give lateness and review to every seller | Starting rule, not a policy | File 29 |
| 2026-12-20 | **Multi-seller attribution review (pasted note):** a 2-seller order is ONE customer order. Each seller gets only its own GMV, but both get the order's lateness and review. Tier shares are over order-seller pairs (97,541), not orders (96,203). Added file 29 F (recount on single-seller orders: Problem tier 6.7% GMV / 13.7% late / 15.1% negative, almost unchanged) and G (2+ seller orders: 1.0% late but 47% negative; 47.5% of their negative texts mention a missing part vs 17.4%) | The rule was already in the code; the results needed a clear label and a sensitivity check. New finding: split parcels drive bad reviews | File 29 F1, F2, G |
| 2026-12-20 | **Phase 4 closed.** Findings: `findings/phase4_delivery_and_sellers.md` | | Next: Phase 5 (RFM) |

## Phase 5: Customers (RFM)

| Date | Decision / finding | Why | Evidence |
|---|---|---|---|
| 2026-12-20 | Customer = customer_unique_id (94,707); customer_id is new for every order (97,910 ids for 97,910 orders) | customer_id can't show repeat buying | File 30 P |
| 2026-12-20 | Scope = Phase 3 scope. 97,910 orders vs 97,905 in Phase 3: the 5 extra orders have no items (GMV 0); GMV matches exactly (13,449,529.68) | Phase 3 counted orders from the item table | File 30 P |
| 2026-12-20 | R and M = NTILE(5); F = order count (97% bought once, so F can't be split into 5 groups); 7 rule-based segments; recency measured to 2018-09-01 | Standard RFM quintiles break when almost everyone has F = 1 | File 30 C |
| 2026-12-20 | Retention tests use only customers with first order before 2018-03-01 (6+ months to return); "came back" = 2nd order on another day | Equal chance to return; 833 of 2,875 repeat customers placed the 2nd order within 1 hour (likely one shopping trip) | File 30 D, D2, E |
| 2026-12-20 | Findings: 97.0% buy once (true return about 2.1%); one-time big-spender segments are 30% of customers and 58% of GMV; 46% of 2nd orders within 30 days; late first delivery 1.99% vs 2.93% came back; 1-2 star first review 2.23% vs 3.15% for 5 stars; first-order value makes no difference; home/fashion categories repeat best | Correlation, not proven cause | File 30 A-E2 |
| 2026-12-20 | **Phase 5 closed.** Findings: `findings/phase5_rfm_customers.md` | | Next: Phase 6 (cohorts) |

## Phase 6: Cohort retention

| Date | Decision / finding | Why | Evidence |
|---|---|---|---|
| 2026-12-21 | Cohort = month of the customer's FIRST-EVER valid order (searched from 2016); 293 customers first seen in 2016 left out; cohorts Jan 2017 - Aug 2018 (94,697 customers; 10 fewer than Phase 5 because they first bought in 2016) | Otherwise 2016 customers look "new" in 2017 | File 31 P |
| 2026-12-21 | Return = order on a later day; months not fully inside the data = NULL, not 0; 90/180-day windows only for cohorts that had the full window | Fair comparison between old and new cohorts | File 31 B, C |
| 2026-12-21 | Findings: month-1 retention 0.48%, then about 0.2-0.3% a month; 180-day return 1.7-2.6% per cohort; 90-day return not improving (mid-2017 about 1.3-1.9%, early 2018 1.1-1.4%) while cohorts grew about 9x; returns add 0.6-2.8% to first-order GMV; late first order 1.02% vs on time 1.33% back in 90 days, but Feb-Mar 2018 cohorts barely differ (effect diluted in averages) | Correlation, not proven cause | File 31 A-E |
| 2026-12-21 | Section D first failed (Msg 130: subquery inside SUM); fixed by counting active customers per cohort and month first | SQL Server rule | File 31 D |
| 2026-12-21 | **Phase 6 closed.** Findings: `findings/phase6_cohort_retention.md` | | Next: Phase 7 (freight and opportunities) |

## Phase 7: Freight and opportunities

| Date | Decision / finding | Why | Evidence |
|---|---|---|---|
| 2026-12-22 | freight_value = freight CHARGED to the customer, not carrier cost. No product cost, commission, carrier cost, payment fees, marketing or refunds exist, so no profit or margin is reported anywhere | Handover guardrail; the fields don't exist | File 32 header |
| 2026-12-22 | Checks match Phase 3 (97,905 orders, 111,752 items, 13,449,529.68 GMV); freight charged 2,234,177.06 = 16.6% of GMV; 383 free-freight items; 26 items without weight | Consistency | File 32 P |
| 2026-12-22 | Phase 2 hypothesis "freight costs more than the product" confirmed: 4,097 items (3.7%), avg price 17.63 vs freight 24.32; only 0.5% of GMV | Closes the open item | File 32 A |
| 2026-12-22 | Freight share vs review: 50%+ freight share = 16.5% negative vs 13.6% (on-time only: 10.7% vs 8.7%); small next to lateness | Lateness removed to isolate freight | File 32 B |
| 2026-12-22 | Free-shipping scenario: freight charged on orders >= 99 / 149 / 199 BRL = 9.7% / 6.6% / 4.7% of GMV (upper limit; carrier cost unknown). **Phase 3 recommendation 1 corrected:** don't set the threshold near the ~90 BRL median | A low threshold would cover 45% of orders | File 32 F; phase3 note |
| 2026-12-22 | Other findings: freight ~1.7-1.8x cross-state at every weight; orders under 50 BRL = 30% of orders, freight = 32.6% of the amount paid; 7+ installments = 12.2% of orders, 26.8% of GMV | | File 32 C-G |
| 2026-12-22 | **Phase 7 closed.** Findings: `findings/phase7_freight_and_opportunities.md` (with an opportunity map across all phases) | | Next: Phase 8 (Power BI + GitHub) |

## Phase 8: Reporting layer, dashboard and documentation

| Date | Decision / finding | Why | Evidence |
|---|---|---|---|
| 2026-12-22 | Power BI reads SQL views in a new schema `rpt` (v_orders, v_items, v_customer_rfm, v_seller_scorecard, v_cohort_retention, v_negative_reviews), not the raw tables | One place for the approved rules, so the dashboard and the findings can't disagree | scripts/05_reporting/01 |
| 2026-12-22 | Complaint labels saved in table `rpt.review_complaints` with the file 24 v4 rules copied unchanged (counts identical: Non-delivery 3,130 ... Invoice 44) | The classifier is too slow to run inside a view | scripts/05_reporting/02 |
| 2026-12-22 | All 18 view checks match the findings (orders 97,910 / 97,905, GMV 13,449,529.68, freight 2,234,177.06, late 6,531, customers 94,707, repeat 2,875, problem sellers 74, cohort customers 94,697, month-1 0.48%, negative reviews 14,396 / 10,758 with text). The first run showed one "DIFFERENT" because the expected value (425) was guessed from a rounded %; it was changed to compare the % | Verified before building the dashboard | scripts/05_reporting/03 |
| 2026-12-22 | Deliverables: `findings/EXECUTIVE_SUMMARY.md` (1 page), root `README.md` for GitHub, `powerbi/POWER_BI_BUILD_GUIDE.md` (model, DAX, 6 pages, number checks), `.gitignore` (raw CSVs not uploaded; link to Kaggle instead) | Portfolio for Upwork | |
| 2026-12-22 | **Power BI loads saved tables, not views.** Loading the 6 views (twice, by accident: names ended in "(2)") left 8 queries waiting for memory (RESOURCE_SEMAPHORE) for 5+ min; SQL Server's query memory had shrunk to 7 MB with about 750 MB of free RAM (Chrome 1.7 GB, Claude 1.3 GB, Power BI 1.1 GB). Added file 04 to save each view as a table (fact_/dim_ names). **Bug found and fixed:** a first table named rpt.orders replaced dbo.orders inside the views (unqualified names look in schema rpt first), so all view base tables are now written as dbo.<name>. Rebuilt after closing Chrome and Power BI: orders 97,910 / GMV 13,449,529.68 / freight 2,234,177.06; items 111,752; customers 94,707; sellers 2,945 (GMV 13,179,777.95); cohort rows 210; negative reviews 14,396; complaint labels 7,719 | Low-RAM laptop; views are heavy | scripts/05_reporting/01, 04 |
| 2026-12-22 | **Dashboard built.** Power BI project (PBIP: TMDL model + PBIR pages) generated by `powerbi/build_pbip.py` from the rpt tables; 6 pages, 9 tables (adds a Date table and a category_rank table for the Top 10 + "All other categories" grouping, built in Power Query). Checks in Power BI match SQL: GMV 13.45M, 97.9k orders, 137.37 avg order, 94.7k customers, 6.8% late, median 10.2 days, 3.0% repeat, month-1 retention 0.48%, Jan-Aug growth +138.3% (health_beauty +522,545 = 12.3% of growth), 4,097 items freight > price, freight 16.6% of GMV. Fixes made while checking: seller pct columns are stored as whole percents (format 0.0\%), matrix right-hand Total column hidden (mixes cohorts of different ages). Saved as `powerbi/olist_marketplace_audit.pbix` + PDF + 6 screenshots | Reproducible, reviewable dashboard | powerbi/ |
| 2026-12-22 | ~~Still to do: build the .pbix~~ done (row above) in Power BI Desktop, add screenshots to the README, and put the repository on GitHub (only with the user's OK) | | |

## Full project review

| Date | Decision / finding | Why | Evidence |
|---|---|---|---|
| 2026-12-23 | **Headline numbers recalculated from the raw CSVs in Python, without the SQL.** Orders 97,910, GMV 13,449,529.68, freight 2,234,177.06, customers 94,707, late 6,531 of 96,203, 72% handed over on time, growth +137% / +138%, retention per cohort, free-shipping thresholds, 4,097 items: all match | An error inside the SQL can't confirm itself | Python (pandas) recount |
| 2026-12-23 | **Corrected: freight is not "almost flat, 18-24 BRL".** By price band it rises from 13.80 (under 25 BRL) to 47.49 (500+). As a share of price it falls from 77% to 5%, so "freight hits cheap items hardest" still holds | The old claim grouped items by freight / price, which mixes both numbers | File 32 A2 (new) |
| 2026-12-23 | **Corrected wording:** growth "only" from new customers -> 96% of the extra orders; "1-2% back within 6 months" -> about 2% (1.7-2.6%); "10% -> 32%" -> 9.2% on time -> 32%; 8.3% -> 8.2% of reviewed orders; true return rate 2.1% -> 2.2% | Checked against the recount | findings/, README |
| 2026-12-23 | **Removed cause claims** ("late delivery causes / drives", "the carrier causes", "cheapest levers") | The project's own rule: correlation is not proof, and there is no cost data. On-time hand-over also fits a promise that was too short | findings/, dashboard |
| 2026-12-23 | Late first order -> fewer returns: solid in Phase 5 (z = 3.3), borderline in Phase 6 (z = 2.0, 58 returns). Now stated | Honest uncertainty | phase5, phase6 |
| 2026-12-23 | Dashboard page 5 defined Repeat as "a later day" but showed 3.0%, which includes same-day orders. Definition fixed; new measure % Back Another Day (2.2%). Page 6 now says its reviews cover 2016-2018 incl. canceled orders (1,019 of 14,396 are outside the sales scope) | Label and number must match | build_pbip.py |
| 2026-12-23 | **Added scripts/01_ddl/00: the repository can now be rebuilt from the CSVs.** Tested end to end in an empty database (01_ddl files 00, 02-05, then 05_reporting 01, 02, 04, 03): all 18 checks OK | 8 of 9 tables had been imported by hand, so there was no script; file 01 is a stricter reference design, not the live schema | Scratch database, dropped after the test |

## Open items
- **Not yet tested:** do the 1,000 Non-delivery complaint orders marked delivered BEFORE the review point to false delivery scans? It needs the v4 text categories joined to the file 28 dates.
- ~~Hypothesis: "frete mais caro que o produto"~~: **done in Phase 7** (file 32 A: 4,097 items).
- ~~Invoice & Documentation and Shipping Cost rules need refining~~: **done in v3/v4** (files 18-19, 21, 24: 44 and 49 reviews).
- Accuracy numbers in file 10 come from typed-in samples of 30 random reviews per category. They can't be reproduced and they belong to the v1 keyword lists.
- v4: 38.8% of negative reviews with a message have no text category (25.0% with neither text nor an order problem), and 3,638 negative reviews have no text at all (an earlier count of 3,582 used a different blank-text test).
