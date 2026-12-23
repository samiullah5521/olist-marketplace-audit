# Phase 5: Who are the best customers, and do they come back?

**Data:** Olist public dataset. Orders purchased Jan 2017 – Aug 2018, not canceled or unavailable (97,910 orders, 13.45M BRL Product GMV).
**Customer:** `customer_unique_id` (**94,707 customers**). The `customer_id` column is new for every order, so it can't show repeat buying.
**RFM:**
- **Recency:** days from the last order to 1 Sep 2018.
- **Frequency:** number of orders.
- **Monetary:** Product GMV. This is sales value, **not profit**.

**Query:** `scripts/04_analysis/30_rfm_customer_segments.sql`

---

## Key findings

### 1. Almost nobody comes back
| Orders per customer | Customers | % of customers | % of GMV |
|---|---|---|---|
| 1 | 91,832 | **97.0%** | 94.4% |
| 2 | 2,640 | 2.8% | 4.8% |
| 3 | 187 | 0.2% | 0.5% |
| 4+ | 48 | 0.05% | 0.2% |

- Only **3% of customers ordered twice or more**, and they bring 5.6% of GMV.
- **The real number is even lower.** For 833 of the 2,875 repeat customers, the 2nd order came **within 1 hour** of the 1st. That is most likely one shopping trip split into two orders, not a return visit. Counting only returns on **another day**, the repeat rate is about **2.2%** (2,054 customers).
- Olist's growth (Phase 3: orders +137%) comes almost entirely from **new customers**: 96% of the extra orders were first orders.

### 2. Because almost everyone buys once, RFM here is really "Recency × Money"
Frequency is 1 for 97% of customers, so it can't be split into 5 groups. Segments were made with simple rules:

| Segment | Customers | % of customers | % of GMV | Avg GMV per customer |
|---|---|---|---|---|
| Champions (repeat, recent) | 1,226 | 1.3% | 2.5% | 270 |
| Repeat, slipping | 1,649 | 1.7% | 3.1% | 252 |
| **New big spenders** (recent, top 40% by spend) | 14,683 | 15.5% | **29.3%** | 268 |
| New, low/mid value | 21,973 | 23.2% | 9.1% | 56 |
| Cooling (6–9 months ago) | 18,321 | 19.3% | 17.8% | 130 |
| **Lost big spenders** (12+ months ago) | 13,968 | 14.7% | **28.8%** | 278 |
| Lost, low/mid value | 22,887 | 24.2% | 9.5% | 56 |

- **The two one-time big-spender groups (one order over about 110 BRL) are 30% of customers but 58% of GMV.**
- Half of that value (13,968 customers, 3.9M BRL) last bought **over a year ago**.
- Spend is very uneven: the median customer spent **90 BRL**, the average is **142**, and the top 1% spent over **1,000**.

### 3. Customers who come back, come back fairly soon
- Among customers whose first order was before March 2018 (6+ months to return), **46% of 2nd orders came within 30 days** (including the same-day ones) and **62% within 90 days**. The median gap is **42 days**.
- So the best time to win a 2nd order is the **first 1–3 months**.

### 4. A bad first experience goes with fewer returns
Customers whose first order was before March 2018 came back on another day **2.87%** of the time (baseline).

| First order | % came back |
|---|---|
| Delivered on time | 2.93% |
| **Delivered late** | **1.99%** (about 1/3 lower) |
| 5-star review | 3.15% |
| **1–2 star review** | **2.23%** (about 30% lower) |

- These gaps are unlikely to be chance (about 3,700 late and 8,000 negative first orders; late vs on time: z = 3.3).
- **First-order value makes no difference** (2.65–2.94% at every price level).
- This links Phase 4 to Phase 5: **late delivery costs bad reviews now *and* fewer repeat orders later.**

### 5. Some categories bring people back more
- **Highest return:** fashion_bags_accessories 4.8%, bed_bath_table 3.8%, furniture_decor 3.7%, sports_leisure 3.6%. These are home and personal items people buy again.
- **Lowest return:** cool_stuff 1.7%, stationery 2.2%, auto 2.3%, electronics 2.3%.

## Recommendations

| # | Insight | Recommendation |
|---|---|---|
| 1 | 97% buy once; growth depends on new customers | Make "2nd order within 90 days" a main KPI. Keep it cheap: Phase 6 shows returns add only about 2% to sales |
| 2 | Most 2nd orders come within 1–3 months | Send a follow-up offer 2–6 weeks after delivery, with products from the same category |
| 3 | Late first delivery = 1/3 fewer returns | Protect first orders most: route new customers' orders to the most reliable sellers and carriers (Phase 4); send an apology voucher when a first order is late |
| 4 | Lost big spenders: 14k customers who gave 29% of GMV | Run a win-back campaign for them first. They are worth about 5x a low-value customer |
| 5 | New big spenders: 15.5% of customers, 29% of GMV | Give them a welcome-back offer before they "cool": the next 3 months decide whether they return |
| 6 | Home and fashion categories repeat best | Use bed_bath_table, furniture_decor and fashion bags in cross-sell and repeat campaigns |

## Limitations
- **Correlation, not proof:** customers with late or bad first orders might differ in other ways too.
- The 20-month window is short, so some customers simply have not had time to return (Sections D and E only use customers with 6+ months).
- This dataset is a sample of Olist's orders, so true repeat rates may be higher.
- Score boundaries (R and M groups) are relative to this dataset. Monetary is sales value, not profit.
- 5 orders in scope have no items (GMV 0). This is why the order count is 97,910 here and 97,905 in Phase 3; GMV matches exactly.
