# Phase 6: Do customers from each month come back, and is it improving?

**Data:** Olist public dataset. Orders not canceled or unavailable, up to 31 Aug 2018.
**Cohort:** all customers whose **first-ever order** was in the same month. There are 20 cohorts (Jan 2017 – Aug 2018) with **94,697 customers**. 293 customers who first bought in 2016 are left out, so they are not counted as "new".
**Return:** an order on a **later day** than the first order. Same-day second orders are one shopping trip.
**Query:** `scripts/04_analysis/31_cohort_retention.sql`

---

## Key findings

### 1. Retention is very low in every cohort
Average share of a cohort that ordered again in a given month after its first month:

| Month after first order | 1 | 2 | 3 | 6 | 12 |
|---|---|---|---|---|---|
| % of cohort buying | **0.48%** | 0.34% | 0.26% | 0.23% | 0.18% |

- Fewer than **1 in 200** customers buys again in the next month. After that it settles at about 2 in 1,000 a month.
- Within **180 days**, only **1.7–2.6%** of each cohort came back. This matches Phase 5 (about 2–3%).

### 2. Retention is NOT improving while the business grows
- Cohorts grew from 752 customers (Jan 2017) to 6,000–7,000 a month (2018), so **acquisition grew about 9x**.
- But the **90-day return rate did not grow**. Mid-2017 cohorts (May–Sep) returned at about **1.3–1.9%**. Early-2018 cohorts (Jan–May) returned at **1.1–1.4%**, a little *lower*.
- **The best cohort** (Sep 2017) reached 2.6% at 180 days. **The weakest** were the first months (Jan–Feb 2017, about 0.9% at 90 days), when the platform was young.

### 3. Returns add very little money
- Within 180 days, return orders added only **0.6–2.8% on top of the first orders' GMV**, which is about **1–4 BRL per customer**.
- Almost all of a customer's value is their **first order**.

### 4. Late first orders: clear per customer, hidden at cohort level
- **Per customer** (cohorts Jan 2017 – May 2018): a late first order → **1.02%** back within 90 days; on time → **1.33%** (about **23% fewer**). This gap is **borderline** on its own (58 returns among 5,687 late first orders; z = 2.0). Phase 5, with a longer window, shows the same direction more clearly (z = 3.3).
- **Per cohort**, the bad months barely show. The Feb and Mar 2018 cohorts (14% and 19% late first orders) returned at 1.24% and 1.10%, close to Jan 2018 (1.21%).
- **Why the difference?** Even in the worst month, 81% of first orders were on time. The effect on the late 19% gets diluted in the cohort average. **An average can hide an effect that is real for a smaller group.**

## Recommendations

| # | Insight | Recommendation |
|---|---|---|
| 1 | Retention is low (about 1.3% in 90 days, 2% in 180 days) and not improving | Track "% of cohort back within 90 days" monthly as a KPI |
| 2 | The first month after purchase has the most returns | Put retention effort in the first 30–60 days: follow-up email, a 2nd-order voucher, related products |
| 3 | Returns add only about 2% to sales | Keep retention work **cheap** (email, CRM automation). Doubling retention would add only about 2% to sales, so the bigger levers are new customers and a good first order |
| 4 | Late first orders → 23% fewer returns | Protect first orders (Phase 4–5): reliable sellers and carriers for new customers |
| 5 | Cohort averages hide effects on subgroups | In the dashboard, let users split cohorts by first-order experience (late / on time, review), not only by month |

## Limitations
- The window is only 20 months. Later cohorts have fewer months to observe; unseen months are left blank, not counted as 0.
- Monthly retention values are small (0.1–0.7%), so one cohort-month moves a lot with only a few customers. Read the trends, not single cells.
- This dataset is a sample of Olist, so the true repeat rates may be higher.
- Correlation, not proof: late-first-order customers may differ in other ways.
