# Phase 3: Where does Olist's money come from, and how is it changing?

**Data:** Olist public dataset. Orders purchased from Jan 2017 to Aug 2018, the 20 full months. Canceled and unavailable orders are excluded.
**Main metric:** **Product GMV** = the total price of the products sold. Freight is reported separately. This is sales value, **not profit**, because the data has no costs.
**Size:** 97,905 orders, **13.45 million BRL** of Product GMV.
**Queries:** `scripts/04_analysis/25` (definition and checks), `26` (monthly trend), `27` (category, state, season).

---

## Key findings

### 1. Sales grew fast, from more customers and not bigger baskets
- Jan–Aug 2018 against Jan–Aug 2017: **orders +137%, GMV +138%, average order +0.4%**. **96% of the extra orders were first orders** by new customers.
- GMV went from 120k BRL a month (Jan 2017) to about 1M BRL a month (spring 2018).
- From June 2018, monthly GMV **flattened** (849k–878k against about 993k in Apr–May). This dataset is a sample, so the slowdown needs confirming with full data.

### 2. One-day events create big peaks
- **Black Friday (24 Nov 2017):** 1,166 orders and 152,654 BRL in one day, about 5 normal days.
- **Mother's Day 2018 (13 May):** in the 7–16 May peak days, *watches_gifts* rose to 12.6% of GMV, from 9.3% in April. Housewares and garden tools also rose.
- **Equal 10-day check:** 7–16 May 2018 averaged **44,473 BRL a day**, against **32,064** for 7–16 April 2018 (**+39%**). *watches_gifts* sold **5,602 BRL a day** against 2,434 (**2.3x**).
- **But 2017 did not show it:** on the same dates in 2017 (Mother's Day was 14 May), *watches_gifts* was only 8.0% of GMV. So the 2018 gift peak may come from a **2018 campaign**, not a pattern that repeats every year.

### 3. No single category dominates
- The top category (*health_beauty*) is only 9.3% of GMV. **18 of 74 categories make 80% of GMV.**
- **Top 5:** health_beauty, watches_gifts, bed_bath_table, sports_leisure, computers_accessories.
- The other 54 categories together make **15.9%** of GMV, more than any single category. Dashboards need an **"Others"** group.
- **Concentration is moderate:** top 1 = 9.3%, top 5 = 39.9%, top 10 = 62.4%. No single category is a big risk; supply or demand trouble in one category would hurt, not sink, the business.

**Three different questions: largest, fastest, and adds the most money** (Jan–Aug 2018 against 2017):

| Question | Answer |
|---|---|
| Largest category | health_beauty (9.3% of GMV) |
| Fastest growth % | baby (+264%), stationery (+263%), watches_gifts (+243%) |
| Added the most money | health_beauty (**+523k BRL**, 12.3% of all growth), watches_gifts (+502k), sports_leisure (+306k) |

- Stationery grew +263%, but only added 98k BRL (2.3% of all growth). Fast growth on a small base adds little money.

**Where did growth come from? (growth decomposition)**
- **Mostly more items sold, not higher prices.** health_beauty: items +217%, average price −2%. watches_gifts: items +331%, average price **−20%** (people bought cheaper watches).
- **Some growth came partly from higher prices:** telephony (price +41%), baby (+27%), housewares (+27%), furniture_decor (+17%).
- **perfumery is not weak demand:** its items grew **+92%** (close to the business), but its average price fell **−26%**, so GMV only grew +43%.
- **Truly lagging (few more items sold):** cool_stuff (items +14%) and toys (+38%).
- *watches_gifts* is #2 in GMV with fewer orders, because its items are expensive (about 200 BRL each).

### 4. Sales are concentrated in the South-East
- **São Paulo alone is 38.3% of GMV**, and SP + RJ + MG make **63.4%**.
- Customers in far states spend **more per order**: CE 171, PE 159, BA 152, against SP 126 BRL. This is a hypothesis to test in Phase 4: high freight may stop people far away from buying cheap items.

### 5. People shop on weekdays, in the afternoon and evening
- **Monday is the best day** (25.4k BRL per calendar day on average). **Saturday is the weakest** (17.3k), about 32% lower.
- Averages use **every calendar date** as the base. Only 6 dates had no orders: 1–4 Jan 2017 and 30–31 Aug 2018, the start and end of the data. The ranking does not change.
- **73% of orders** are placed between 12:00 and 23:59. Only 4.8% are at night.
- This shows **when orders happen**, not **when visitors convert**. The data has no website visits, so conversion rate (orders ÷ sessions) can't be measured.

## Recommendations

| # | Insight | Recommendation |
|---|---|---|
| 1 | Growth came from more orders, not bigger baskets | Grow the basket: bundles and "frequently bought together". **Updated after Phase 7:** a free-shipping threshold near the typical order (about 90 BRL) would cover almost half of all orders (freight charged on them = 9.7% of GMV). Test a high threshold (about 199 BRL) first |
| 2 | Black Friday and the May 2018 gift peak create big spikes | Plan stock, seller and carrier capacity weeks before Black Friday; repeat and measure the May gift campaign (it did not appear in 2017, so check what drove it in 2018) |
| 3 | health_beauty and watches_gifts added the most money; baby and stationery grew fastest from a small base | Protect and grow the two big contributors first; treat baby, stationery and telephony as growth bets; look into weak demand for cool_stuff and toys; check perfumery pricing (more items sold, but prices fell 26%) |
| 4 | 63% of GMV is in 3 states | Protect delivery speed in SP, RJ and MG (most customers are there); test cheaper shipping for the North-East, where order values are higher |
| 5 | Most orders happen on weekdays and in the afternoon and evening | Time promotions for Monday and Tuesday, midday to evening, and test weekend offers. Test both with A/B tests, because without visit data we don't know when visitors convert best |

## Limitations
- GMV is sales value, not Olist's commission and not profit.
- The dataset is a sample; the 2018 flattening may come from how the data was extracted.
- The Mother's Day effect is based on timing and category shares, not on a controlled test, and 2017 did not show it.
- Average item price changes mix two things: the same products changing price, and customers switching to cheaper or dearer products. The data can't separate them without product-level price history.
- No visit or session data, so there is no conversion analysis.
- Purchase times are used as recorded; their timezone is not documented.
