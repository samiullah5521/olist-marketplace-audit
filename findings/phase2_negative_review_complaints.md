# Phase 2: Why do Olist customers leave negative reviews?

**Dataset:** Olist Brazilian e-commerce (public dataset), reviews created 2 Oct 2016 to 31 Aug 2018.
**Tools:** SQL Server (T-SQL). All queries are in `scripts/04_analysis/` (files 08 to 24).
**Status:** Phase 2 closed on 18 Dec 2026 with classification v4 (`24_complaint_classification_v4.sql`).

---

## 1. Question

Negative reviews (1 or 2 stars) hurt sellers and the marketplace. **What are customers complaining about, and which problems should be fixed first?**

## 2. Data and scope

| Population | Reviews | Note |
|---|---|---|
| All reviews | 98,410 | distinct `review_id` |
| Negative reviews (score 1–2) | 14,396 | 14.6% of all reviews |
| Negative, **with** a comment | **10,758** | analysed below (= 100% in every table) |
| Negative, **without** a comment | 3,638 | 25.3% of negative reviews; no text to classify |

**Unit of analysis:** one distinct review (`review_id`). A review linked to several orders is counted once.

## 3. Method

1. **Rule-based text classification** of the comment, written in Portuguese.
   - A review gets a category when its text contains one of the category's keywords. Text is lower-cased, line breaks are removed, and both spellings are listed (*não* / *nao*), because the database collation is accent-sensitive.
   - **Multi-label:** one review can be in several categories (for example "late AND missing an item"). That's why category counts add up to more than the total.
2. **Every new keyword was tested before it was adopted** (files 18–23), in three ways:
   - how many reviews it adds;
   - reading real matched comments, to see whether they are genuine complaints;
   - an order-data check: do the matched orders show the delivery problem the words describe?
3. **A second, fact-based signal** from the `orders` table marks a review whose order was **never delivered** or **delivered after the estimated date**. It is kept separate from the text categories.
4. **Versions:** v1 → v4. The share of reviews with no text category fell from 58.3% to 47.3%, then 46.5%, then **38.8%**.

## 4. Key findings

### Finding 1: Delivery is the dominant problem
**41.4% of negative reviews with a comment (4,458) are on orders that were late or never delivered**, according to the order data (groups 1 and 3 in the next table).

| Group (every review in exactly one) | Reviews | % |
|---|---|---|
| 1. Text category + order problem | 2,976 | 27.7% |
| 2. Text category only | 3,612 | 33.6% |
| 3. Order problem only (the comment names no matched reason) | 1,482 | 13.8% |
| 4. Neither | 2,688 | 25.0% |

Group 3 is 594 orders never delivered and 888 delivered late. **Combining text with facts explains 75% of negative reviews,** against 61% from text alone.

### Finding 2: Complaint categories (v4)
| Category | Reviews | % of 10,758 |
|---|---|---|
| Non-delivery ("não recebi", "não foi entregue", "aguardando o produto"…) | 3,130 | 29.1% |
| Missing Items (partial delivery, missing parts) | 1,408 | 13.1% |
| Product Quality (defect, broken, damaged, poor quality) | 872 | 8.1% |
| Late Delivery (atraso, fora do prazo…) | 717 | 6.7% |
| Wrong Product | 450 | 4.2% |
| Refund & Cancellation | 441 | 4.1% |
| Customer Service (no reply, no response) | 248 | 2.3% |
| Product Authenticity (fake, replica) | 122 | 1.1% |
| Last-mile Failure (paid for delivery, had to collect at the post office) | 110 | 1.0% |
| Misleading Description | 78 | 0.7% |
| Stock Availability | 50 | 0.5% |
| Shipping Cost / Freight | 49 | 0.5% |
| Invoice & Documentation | 44 | 0.4% |

*Don't add the rows together: a review can be in several categories.*

### Finding 3: "I didn't receive it" usually means "it's late"
The Non-delivery reviews cover 3,170 review–order pairs. The order data shows what happened to them:

| What happened to the order | Pairs | % |
|---|---|---|
| Never delivered (no delivery date) | 730 | 23% |
| **Delivered after the customer wrote the review** | **1,440** | **45%** |
| Delivered on or before the review date | 1,000 | 32% |

- **The biggest group arrived after the customer complained.** For them, the review records a delay at the moment of the review, not a lost parcel.
- For comparison, across all negative reviews only 27% were written before the parcel arrived (orders with a delivery date). For Non-delivery reviews the figure is 59%.
- **The 1,000 pairs marked delivered *before* the customer said "not received" need attention.** Some comments say tracking shows "delivered" but nothing arrived. This could mean false delivery scans, a delivery to the wrong address, or a partial delivery. It is a hypothesis to test in Phase 4 (Delivery).

### Finding 4: Product and seller problems are the second block
- Missing items (13.1%), quality and damage (8.1%), wrong product (4.2%), authenticity (1.1%) and misleading descriptions (0.7%) point first to the **seller or the packing**. Some damage or loss can also happen in transport, and Phase 4 found that part of the "missing items" are orders split into several parcels.
- Damage words ("quebrada", "amassado", "rasgado") point to packaging or handling.

### Finding 5: Smaller issues that need a specific fix
- **Last-mile failure (110):** the customer paid for home delivery but had to collect the parcel at the post office, sometimes after a false "nobody home" attempt. The fix is with the **carrier**.
- **Invoice (44):** most say "nem a nota fiscal foi emitida" (not even the invoice was issued), meaning the **seller had not dispatched** the order weeks after purchase.
- **Freight cost (49):** complaints that freight costs more than the product. This can be tested in Phase 7 with `freight_value > price`.

## 5. Recommendations (for the business)

| # | Problem | Recommendation | How to measure |
|---|---|---|---|
| 1 | Late or missing deliveries are behind 41% of negative reviews with a comment | Make delivery estimates realistic per route, and warn customers before a parcel goes late | % of orders delivered after the estimate; negative-review rate on late orders |
| 2 | Reviews written before the parcel arrives | Send the review request after the **confirmed** delivery, not at the estimated date | Share of Non-delivery reviews written before delivery (today 45%) |
| 3 | "Delivered" orders the customer says never arrived | Audit carrier delivery confirmations; ask for proof of delivery on disputed orders | Disputed deliveries per carrier or region (Phase 4) |
| 4 | Missing, wrong and damaged items | Seller scorecard on these complaint rates; packing and quantity checks for repeat offenders | Complaint rate per seller and product category |
| 5 | Last-mile and invoice failures | Raise with the carrier (home-delivery attempts) and the sellers (dispatch time) | Counts per carrier or seller, tracked monthly |

## 6. Limitations (read before using the numbers)

- **Counts are a lower bound.**
  - 25% of reviews with a comment are still unexplained. Reading 15 of them, about 12 were real complaints in phrasings no keyword covers.
  - The 3,638 negative reviews with no comment can't be classified by text at all.
- **Keyword rules, not a trained model.** Precision was judged by reading targeted examples for each new keyword. That is not a random-sample accuracy estimate, so no accuracy % is claimed.
- **"Late" means after Olist's own estimated delivery date,** which may differ from what the customer was promised at checkout.
- **`review_creation_date` has no time of day,** so a review written on the delivery day counts as "on or after delivery".
- **The data is 2016–2018,** a historical public dataset. Patterns describe that period.

## 7. Checks done before publishing

- **Grain:** the review table has one row per review (10,758 rows = 10,758 distinct `review_id`).
- **Joins:** 10,758 reviews link to 10,889 orders. Order flags use "any of the review's orders" (`MAX`), so reviews are not double-counted.
- **Totals:** groups 1–4 add up to 10,758 (100%). 14,396 negative = 10,758 with a comment + 3,638 without.
- **Edge cases:** only 8 orders have status `delivered` but no delivery date, which is negligible.
- **Every keyword change** is recorded with its evidence in `DECISION_LOG.md`.

## 8. Next

- **Phase 3:** Revenue and sales.
- **Phase 4:** Delivery and logistics, which will test the hypotheses above by carrier route, state, seller and product category.
