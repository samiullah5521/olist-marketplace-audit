# Phase 4: Is delivery hurting the business?

**Data:** Olist public dataset. Orders purchased Jan 2017 – Aug 2018.
**Base:** **96,203 delivered orders** that have a delivery date. Lateness and review links also use 1,621 orders that never arrived and were not canceled.
**Late means:** the order arrived on a **date after the promised (estimated) date**.
**Queries:** `scripts/04_analysis/28` (delivery and reviews), `29` (seller scorecard).

---

## Key findings

### 1. Most orders arrive early, because the promise is very cautious
- The median delivery takes **10.2 days**. The average promise is **24.3 days**.
- **Only 6.8% of delivered orders are late.** On-time orders arrive on average **13 days before** the promised date.
- Late orders are late by **10.6 days on average**. When delivery fails, it fails badly.
- 1 in 10 orders takes **more than 23 days**.

### 2. Lateness is the strongest link to bad reviews found so far
| When the order arrived | Avg review | % negative (1–2 stars) |
|---|---|---|
| 8+ days early | 4.3 | 9% |
| On the promised day | 4.0 | 12% |
| 1–3 days late | 3.3 | **32%** |
| 4–7 days late | 2.1 | **68%** |
| 8+ days late | 1.7 | **about 80%** |
| Never arrived | 1.8 | 75% |

- On time overall, 9.2% of reviews are negative. So 1–3 days late goes with **about 3x more** bad reviews.
- Late and never-delivered orders are **8.2% of reviewed orders but 38.8% of all negative reviews.**
- Even among on-time orders, **faster is better**: under 3 days scores 4.48 (6.7% negative), 21+ days scores 3.92 (15.4% negative).
- Phase 2 found the same from the text side: Non-delivery is the biggest complaint category.

### 3. Most of the time is spent with the carrier, and most late orders were handed over on time
- Median stages: approval **0.3 hours** → seller hands over to carrier **1.8 days** → carrier delivers **7.1 days**.
- Sellers missed their hand-over deadline on **8.9% of orders**. Those orders are late **21%** of the time, against 5% when the seller was on time.
- Even so, **72% of late orders had the seller on time**. Most lateness appears after the hand-over: in transport, or because the promise was too short for the route. The data can't separate the two.

### 4. Lateness had bad months: Nov 2017 and Feb–Mar 2018
- % late: **Nov 2017 12.4%** (Black Friday rush), **Feb 2018 14.1%, Mar 2018 19.0%**, against about 3–5% in normal months.
- Reviews dropped in the same months (3.81–3.99, against about 4.2–4.3).
- The data does not say **why** Feb–Mar 2018 was bad. Ask the carriers.

### 5. Several North-East states are weak. SP is fast and happy
- **Most often late:** AL 21.5%, MA 17.5%, SE 15.4%, PI 13.9%, CE 13.8%, BA 12.2%. These states also have the lowest reviews (about 3.8–3.9). PE, PB and RN are closer to average (9–10%).
- **RJ is a surprise:** close to SP, yet 12.1% late with a 3.97 review. It is the #2 market, so this matters a lot.
- **SP:** 8.7 days on average, 4.5% late, review 4.25.
- Far North states (AM, AP, RO, AC) are rarely "late" only because their promise is about 40–47 days. They are slow, not reliable.
- Same-state orders take **7.9 days** (4.6% late); cross-state orders take **15.2 days** (8.2% late) and cost **75% more freight** (26.55 against 15.19 BRL).

### 6. Phase 3 hypothesis checked: freight and cheap orders
- Freight is **13.9% of GMV in SP** but **20–28%** in North and North-East states.
- In SP, **33%** of orders are under 50 BRL; in far states, only about **16–26%**.
- This **fits** the idea that high freight puts people off small, cheap orders far away. It is consistent, not proven.

### 7. Seller scorecard: a few bad sellers, but lateness is spread out
- **2,945 sellers.** The top 10% of sellers make **67% of sales**. 1,712 sellers have fewer than 10 orders.
- Sellers with 30+ orders were sorted into tiers:

| Tier | Sellers | % of sales | % of late orders | % of negative reviews |
|---|---|---|---|---|
| Good | 414 | 52.6% | 44.4% | 45.5% |
| Watch | 137 | 17.8% | 25.7% | 24.2% |
| **Problem** | **74** | **6.8%** | **13.7%** | **14.7%** |
| Small (<30 orders) | 2,320 | 22.8% | 16.2% | 15.5% |

- **How to read this table:** it counts **order-seller pairs** (97,541), not orders (96,203). An order from 2 sellers is **one customer order**. Each seller gets only its own items' sales, but **both** get the order's lateness and review, because the data doesn't say which seller caused the problem.
- **Check:** recounted with single-seller orders only (every order counted once), the shares hardly change. Problem sellers: 6.7% of sales, 13.7% of late orders, 15.1% of negative reviews. The conclusion holds.
- **Problem sellers bring twice as many bad reviews as their share of sales** (14.7% against 6.8%), and also about twice their share of orders (7.7%). The tier rule uses lateness and reviews, so some of this gap is built in: read it as the *size* of the problem, not as a discovery.
- The worst sellers miss their hand-over deadline on **30–55%** of orders, and up to 60% of their reviews are negative.
- **One big seller to fix first:** seller `7c67e144` (SP) has 1.4% of all sales, misses the deadline on 30% of orders, and gets 25% negative reviews.
- Late orders are **not** concentrated in a few sellers. The 50 sellers with the most late orders have 38% of late orders, close to their 32% share of orders. So lateness looks mostly like a **carrier and route problem**, not a few bad sellers.

### 8. Orders from 2+ sellers get 4x more bad reviews, most likely because they arrive in pieces
- Only **1,272 orders (1.3%)** have items from 2+ sellers. They are almost never "late" (1.0%), yet **47% get a negative review**, against 12% for single-seller orders.
- In those negative reviews, **47.5%** of the texts mention a missing part ("only received half", "the order was split into delivery 01, 02 and 03"), against **17.4%** for single-seller orders.
- Each seller ships separately, so the customer gets one parcel and reviews before the rest arrives. This explains part of Phase 2's "Missing Items" complaints (rough keyword check, not the Phase 2 classifier).

## Recommendations

| # | Insight | Recommendation |
|---|---|---|
| 1 | Even 1–3 days late goes with 3x more negative reviews | Treat "late" as an alert: message the customer before the promised date passes, with a new date or a small voucher |
| 2 | 72% of late orders happen after the seller hands over | Review carrier performance by route; move volume away from carriers or routes with the most late orders (North-East, RJ) |
| 3 | Promises are about 14 days longer than real delivery | Test shorter, more accurate promised dates in fast regions (SP, MG, PR). A shorter promise can win sales, but keep a buffer, because late orders cost so much |
| 4 | Sellers who miss the hand-over deadline are late 4x more | Warn sellers before the shipping limit; use late-hand-over rate in seller ranking and fees |
| 5 | 74 Problem sellers bring 2x their share of bad reviews | Put Problem sellers on an improvement plan; start with the biggest (`7c67e144`) |
| 6 | Same-state orders are twice as fast and cheaper | Recruit sellers inside the North-East and RJ, so more orders ship within the state |
| 7 | Lateness spikes at peaks (Black Friday) | Book extra carrier capacity before November and other peak dates |
| 8 | 2+ seller orders get 4x more bad reviews (split parcels) | At checkout and in tracking, say clearly "your order arrives in X parcels"; send the review request only after the LAST parcel arrives |

## Limitations
- **Correlation, not proof:** late orders and low reviews go together, but other things (product problems) can also cause low reviews.
- In orders with 2+ sellers (1,272 orders), the lateness and review are given to every seller in the order. Seller-level shares therefore count such an order once per seller; they are not separate customer orders. The single-seller recount (file 29 F2) shows that this doesn't change the conclusions.
- Tier limits (15% late, 3.8 review) are a starting rule, not a fixed policy.
- The last months (especially Aug 2018) look faster partly because slow orders bought then had not arrived when the data was extracted.
- 165 orders have a carrier date before the purchase date (bad data). They are left out of the stage times only.
- Phase 2 counted "late" with full timestamps (7,822 orders). Phase 4 compares dates (6,531 orders), so an order delivered on the promised day is on time.
