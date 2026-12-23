# Executive summary: E-commerce Marketplace Performance Audit

**Business:** Olist, a Brazilian online marketplace (public dataset).
**Period:** Jan 2017 – Aug 2018.
**Scale:** 97,905 orders, 94,707 customers, 2,945 sellers, **R$ 13.45M product sales** (plus R$ 2.23M freight charged).
**Tools:** SQL Server (T-SQL), Power BI.
**Note:** the data has no cost fields, so every figure is sales or freight charged, **not profit**.

---

## The 5 things leadership should know

**1. Growth came almost entirely from new customers.**
- Sales grew **+138%** year on year (Jan–Aug), but the average order stayed flat (+0.4%). **96% of the extra orders were first orders.**
- **97% of customers buy only once.** Only about 2% of each monthly group (1.7–2.6%) comes back within 6 months, and this is **not improving** while acquisition grew about 9x.

**2. Late delivery has the strongest link to unhappy customers.**
- Only 6.8% of orders arrive late, but late and undelivered orders (8% of orders) account for **39% of all negative reviews**.
- Orders just **1–3 days late get 3x more** bad reviews than on-time orders (9% → 32%).
- A late *first* order goes with **23–32% fewer** customers coming back.

**3. Most lateness happens after the seller hands over the parcel.**
- **72% of late orders** were handed to the carrier on time, so the delay came in transport or from a promise that was too short.
- The worst areas are **several North-East states (AL, MA, SE, PI, CE, BA) and Rio de Janeiro** (12–22% late), and the worst months were **Nov 2017 and Feb–Mar 2018**.
- **74 "problem" sellers** bring twice their share of bad reviews.

**4. Split parcels confuse customers.**
- Orders from 2+ sellers arrive in separate parcels. Only 1.3% of orders, but **47% get a negative review**, mostly "part of my order is missing".

**5. Freight hurts cheap orders, and free shipping must be priced carefully.**
- Freight grows much more slowly than price: about R$ 14 on items under R$ 25 and R$ 23 on items of R$ 100–199. On orders under R$ 50, **a third of what customers pay is freight**.
- Free shipping from R$ 99 would cover **45% of orders** (freight charged on them = 9.7% of sales). From R$ 199 it is 4.7%.

## Top recommendations

| Priority | Action | Why |
|---|---|---|
| 1 | **Fix delivery on the worst routes**: review carriers for the North-East and RJ; book capacity before Black Friday | Strongest link to bad reviews, and to fewer repeat customers |
| 2 | **Warn before a delay**: message the customer before the promised date passes, with a new date or a voucher | 1–3 days late already goes with 3x more bad reviews |
| 3 | **Protect first orders**: route new customers to reliable sellers and carriers | Customers with a late first order come back 23–32% less often |
| 4 | **Win the 2nd order in 30–60 days** with cheap automated emails; track "% of cohort back within 90 days" monthly | Only about 2% return within 6 months, and it is flat. Keep the cost low, since returns add only about 2% to sales |
| 5 | **Win back 14k lost big spenders** (29% of sales, gone 12+ months) | Highest-value group to reactivate |
| 6 | **Explain split parcels** at checkout, and ask for the review only after the last parcel | 47% negative today |
| 7 | **Put problem sellers on an improvement plan**, starting with the largest | 74 sellers, 2x their share of bad reviews |
| 8 | **Test free shipping from about R$ 199** and grow small baskets with bundles | Lower thresholds give away too much freight |

## What the data can't answer
- **Profit and margin:** no product cost, commission rate, carrier cost, payment fees or refunds.
- **Conversion:** no website visit data, so order times are not conversion rates.
- **Cause and effect:** links (for example lateness → bad reviews) are strong and consistent, but they come from observation, not experiments. A/B tests are recommended before big changes.

*Details: `findings/phase2` to `phase7` notes; dashboard in `powerbi/`.*
