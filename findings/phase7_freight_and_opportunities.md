# Phase 7: What does freight tell us, and where are the opportunities?

**Data:** Olist public dataset. Same scope as Phase 3: 97,905 orders, 111,752 items, **13.45M BRL Product GMV**.
**Query:** `scripts/04_analysis/32_freight_and_opportunities.sql`

## First: what this data can and can't say about profit
- `freight_value` is the **freight charged to the customer** for each item at checkout. It is **not** what Olist or the seller paid the carrier.
- The data has **no product cost, no Olist commission rate, no carrier cost, no payment or installment fees, no marketing cost and no refunds**.
- So **nothing in this report is profit or margin.** Every number is sales value or freight charged.
- To measure profit, a client would need: product cost (COGS), commission rate, real carrier invoices, payment fees and refunds/chargebacks.

---

## Key findings

### 1. Customers paid 2.23M BRL in freight, 16.6% on top of product sales
- **Freight grows much more slowly than price:**

| Item price (BRL) | Items | Avg price | Avg freight | Freight as % of price |
|---|---|---|---|---|
| under 25 | 13,339 | 17.82 | 13.80 | **77.4%** |
| 25–49 | 25,379 | 38.39 | 15.26 | 39.8% |
| 50–99 | 32,901 | 74.79 | 17.87 | 23.9% |
| 100–199 | 26,831 | 143.12 | 23.09 | 16.1% |
| 200–499 | 10,111 | 296.14 | 30.05 | 10.1% |
| 500+ | 3,191 | 922.14 | 47.49 | 5.1% |

- *Correction (23 Dec 2026):* an earlier version said freight was "almost flat, 18–24 BRL". That came from grouping items by freight ÷ price, which mixes the two. Grouped by price, it rises from about 14 to 47 BRL (dearer items are also heavier).
- **So it hits cheap items hardest:**
  - **4,097 items (3.7%)** had freight **higher than the item's price**: an average 17.63 BRL item with 24.32 BRL freight.
  - Another **13.2%** of items paid freight of 50–100% of their price.
  - Together these items are only **4.2% of GMV**. They are many small sales.
- This confirms the Phase 2 complaint "frete mais caro que o produto" (freight costs more than the product). It is real, but it affects small items.

### 2. Cheap orders: one-third of the money is freight
| Order value | % of orders | % of GMV | Freight as % of what the customer paid |
|---|---|---|---|
| under 50 BRL | 29.8% | 6.9% | **32.6%** |
| 50–99 | 28.7% | 15.8% | 20.2% |
| 100–199 | 26.2% | 27.4% | 14.8% |
| 200–499 | 11.6% | 25.1% | 10.5% |
| 500+ | 3.7% | 24.8% | 5.9% |

- **Almost 60% of orders are under 100 BRL**, but they make only **23% of GMV**.

### 3. Weight and distance drive freight
| Item weight | Same state | Other state |
|---|---|---|
| under 0.5 kg | 9.96 | 18.36 |
| 0.5–2 kg | 12.43 | 20.71 |
| 2–5 kg | 15.70 | 26.32 |
| 5–10 kg | 20.01 | 36.05 |
| 10 kg+ | 36.03 | 65.90 |

- At every weight, shipping to **another state costs about 1.7–1.8x** more.
- Even the lightest items pay about 10–18 BRL, which is why cheap, light items (telephony accessories: 9.5% of items have freight over price) suffer most.
- **Highest freight share of sales:** office_furniture 25% (heavy, about 11 kg), furniture_decor 23.7%, housewares 23.2%, telephony 22%.
- **Lowest:** computers 4.4%, watches_gifts 8.4%, small_appliances 8.4% (expensive items).

### 4. High freight goes with slightly worse reviews, but much less than lateness
| Freight share of the order | % negative (all) | % negative (on-time orders only) |
|---|---|---|
| under 10% | 13.6% | 8.7% |
| 50%+ (freight ≥ product) | 16.5% | **10.7%** |

- I compared **on-time orders only**, so lateness can't explain it. The gap is about **2 points**.
- Compare Phase 4: 1–3 days late goes with 32% negative reviews, against about 9% on time. **Freight annoys customers; lateness angers them.**

### 5. A free-shipping threshold is expensive if set low
If shipping were free above a threshold, someone (Olist or sellers) would have to pay the freight that customers paid on those orders:

| Free shipping from | % of orders that qualify | Freight charged on them | as % of GMV | Orders 20 BRL below (could top up) |
|---|---|---|---|---|
| 99 BRL | 44.6% | 1.31M | **9.7%** | 9.6% |
| 149 BRL | 26.2% | 0.89M | 6.6% | 5.8% |
| 199 BRL | 16.5% | 0.64M | **4.7%** | 3.2% |

- Real carrier cost is unknown (Olist may pay less than it charges), so these are **upper limits**.
- **Correction to Phase 3:** Phase 3 suggested a threshold "just above the typical order (about 90 BRL)". At that level almost half of all orders would get free shipping. Any threshold should be **tested**, starting high (about 199 BRL).

### 6. Installments make big orders possible
| Payment | % of orders | % of GMV | Avg order |
|---|---|---|---|
| one payment | 48.5% | 35.4% | 100 |
| 2–3 installments | 23.0% | 19.1% | 114 |
| 4–6 installments | 16.3% | 18.7% | 157 |
| **7+ installments** | **12.2%** | **26.8%** | **302** |

- **12% of orders on 7+ installments bring 27% of sales.** Brazilian customers use installments to afford bigger purchases.
- The cost of offering installments (card fees, interest) is not in the data.

## Opportunity map (all phases)
These are sizes from the data, **not profit estimates**.

| Opportunity | Size in the data | Phase |
|---|---|---|
| Fix late and missing deliveries | Late + never delivered = 8.2% of orders but **39% of negative reviews**; late first order = 23–32% fewer returns | 4, 5, 6 |
| Split-parcel orders | 1.3% of orders, **47% negative**; half the complaints are "part missing" | 4 |
| Win back lost big spenders | 13,968 customers who spent **3.9M BRL** (29% of GMV) and haven't bought for 12+ months | 5 |
| 2nd order in the first 30–60 days | Only about 2% back within 180 days, and not improving | 5, 6 |
| Lift small orders | 30% of orders are under 50 BRL, and a third of what they pay is freight | 7 |
| Protect high-installment buyers | 12% of orders, 27% of GMV | 7 |
| Grow sellers inside far regions | Same-state shipping is about 45% cheaper and twice as fast | 4, 7 |

## Recommendations

| # | Insight | Recommendation |
|---|---|---|
| 1 | Freight weighs most on cheap items (77% of the price under 25 BRL) | Bundles and "add one more item" offers for cheap, light products; show the freight early, not only at checkout |
| 2 | Free shipping at 99 BRL would cover 45% of orders | Test free shipping from about 199 BRL first, and measure basket growth against freight absorbed |
| 3 | Cross-state shipping costs 1.7–1.8x | Recruit sellers inside the North / North-East; show "ships from your state" in search |
| 4 | Heavy categories (furniture, housewares) pay 23–25% freight | Negotiate carrier rates for bulky items; consider regional stock for top furniture sellers |
| 5 | 7+ installments = 27% of GMV | Keep interest-free installments for high-value categories, after checking their fee cost (data needed) |
| 6 | Profit can't be measured | Ask for product cost, commission, carrier invoices, payment fees and refunds before any margin decision |

## Limitations
- No cost data, so no profit, margin or ROI claims.
- Freight charged ≠ carrier cost, so the threshold scenario is an upper limit.
- 26 items have no weight; their weight band is "unknown".
- Freight and review links are correlation, not proof.
