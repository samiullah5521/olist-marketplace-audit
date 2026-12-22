/*
==========================================================================
 File     : 04_analysis/27_gmv_by_category_state_and_season.sql
 Category : Analysis (Phase 3, step 3: WHERE does the money come from?)
 Purpose  : Break Product GMV down by what, where and when:
              A. Categories: top 20 by Product GMV, share, cumulative
                 share, average item price, growth Jan-Aug 2018 vs 2017,
                 plus one 'All other categories' row so shares add to 100%.
              A2. Growth decomposition (top 20, Jan-Aug 2018 vs 2017):
                 BRL added, and whether growth came from more items, more
                 orders or higher prices. Largest, fastest-growing and
                 biggest-contributing are three different things.
              B. Concentration: how many categories make 80% of GMV,
                 and the share of the top 1 / top 5 / top 10.
              C. Peak check: top categories on the May 2018 peak days
                 (7-16 May, around Mother's Day on 13 May) vs April 2018
                 (category SHARES only; the periods have different lengths).
              C2. Equal-period check: average orders and GMV PER DAY for
                 7-16 May 2018 vs 7-16 Apr 2018 vs 7-16 May 2017.
              D. Customer states: orders, GMV, share, average order GMV.
              E. Weekday pattern: average orders and GMV per CALENDAR day
                 (every date in the window counts, days with no orders = 0).
              F. Hour of day: share of ORDERS per time band. This is not a
                 conversion rate: the data has no visits or sessions.
 Metric   : Product GMV = SUM(price), each price rounded to exact cents as
            DECIMAL(12,2) first (approved 2026-12-20, see DECISION_LOG.md).
 Scope    : Orders NOT canceled or unavailable, purchased 2017-01-01 to
            2018-08-31 (same as file 26: 97,905 orders, 13,449,529.68 BRL).
 Units    : A-C at ITEM level summed per category (an order with items in
            two categories adds GMV to both; orders = distinct order_id, so
            category order counts can add up to more than the total).
            D-F at ORDER level.
 Notes    : - Category names come from product_category_name_translation
              (columns column1 = Portuguese, column2 = English; its first
              row is the CSV header stored as data, which joins to nothing).
              2 categories have no English name, so the Portuguese name is
              kept; products with no category become 'unknown'.
            - Customer state = customers.customer_state of the order.
 When run : Read-only. Temporary table #Items is dropped at the end.
==========================================================================
*/

SET NOCOUNT ON;

-- One row per item in scope, with category, state and purchase time
IF OBJECT_ID('tempdb..#Items') IS NOT NULL DROP TABLE #Items;

SELECT
    O.order_id,
    O.order_purchase_timestamp                                   AS purchased_at,
    CAST(O.order_purchase_timestamp AS DATE)                     AS purchase_date,
    C.customer_state,
    COALESCE(T.column2, P.product_category_name, 'unknown')      AS category,
    CAST(ROUND(I.price, 2) AS DECIMAL(12,2))                     AS price
INTO #Items
FROM orders O
JOIN order_items I    ON I.order_id   = O.order_id
JOIN customers C      ON C.customer_id = O.customer_id
LEFT JOIN products P  ON P.product_id = I.product_id
LEFT JOIN product_category_name_translation T ON T.column1 = P.product_category_name
WHERE O.order_status NOT IN ('canceled', 'unavailable')
  AND O.order_purchase_timestamp >= '2017-01-01'
  AND O.order_purchase_timestamp <  '2018-09-01';

-- Check: must match file 26 (97,905 orders, 13,449,529.68 BRL)
SELECT COUNT(DISTINCT order_id) AS orders, SUM(price) AS product_gmv, COUNT(*) AS items
FROM #Items;


-- A. Top 20 categories by Product GMV, plus one 'All other categories' row
--    (category ranks are saved first in a small table; joining a ranked CTE
--     back to every item row made SQL Server recompute it and run for minutes)
IF OBJECT_ID('tempdb..#CatRank') IS NOT NULL DROP TABLE #CatRank;
SELECT category, ROW_NUMBER() OVER (ORDER BY SUM(price) DESC) AS rn
INTO #CatRank
FROM #Items
GROUP BY category;

WITH Grouped AS
(
    SELECT
        CASE WHEN C.rn <= 20 THEN C.category ELSE 'All other categories' END  AS category,
        MIN(C.rn)                                                             AS sort_rank,
        COUNT(DISTINCT C.category)                                            AS categories,
        COUNT(DISTINCT I.order_id)                                            AS orders,
        COUNT(*)                                                              AS items,
        SUM(I.price)                                                          AS product_gmv,
        SUM(CASE WHEN I.purchased_at <  '2017-09-01' THEN I.price ELSE 0 END) AS gmv_jan_aug_2017,
        SUM(CASE WHEN I.purchased_at >= '2018-01-01' THEN I.price ELSE 0 END) AS gmv_jan_aug_2018
    FROM #Items I
    JOIN #CatRank C ON C.category = I.category
    GROUP BY CASE WHEN C.rn <= 20 THEN C.category ELSE 'All other categories' END
)
SELECT
    category,
    categories,
    orders,
    product_gmv,
    CAST(100.0 * product_gmv / SUM(product_gmv) OVER () AS DECIMAL(5,1)) AS pct_of_gmv,
    CAST(100.0 * SUM(product_gmv) OVER (ORDER BY sort_rank ROWS UNBOUNDED PRECEDING)
         / SUM(product_gmv) OVER () AS DECIMAL(5,1))                     AS cumulative_pct,
    CAST(product_gmv / items AS DECIMAL(12,2))                           AS avg_item_price,
    CAST(100.0 * (gmv_jan_aug_2018 - gmv_jan_aug_2017) / NULLIF(gmv_jan_aug_2017, 0)
         AS DECIMAL(7,1))                                                AS growth_2018_vs_2017_pct
FROM Grouped
ORDER BY sort_rank;


-- A2. Growth decomposition, Jan-Aug 2018 vs Jan-Aug 2017 (top 20 by total GMV)
--     gmv_added_brl  = how much money the category ADDED (biggest contributor)
--     growth %       = how FAST it grew (small categories can grow fast)
--     items / orders / avg item price changes show WHERE the growth came from
WITH Y AS
(
    SELECT
        category,
        SUM(price)                                                             AS product_gmv,
        SUM(CASE WHEN purchased_at <  '2017-09-01' THEN price ELSE 0 END)      AS gmv_17,
        SUM(CASE WHEN purchased_at >= '2018-01-01' THEN price ELSE 0 END)      AS gmv_18,
        SUM(CASE WHEN purchased_at <  '2017-09-01' THEN 1 ELSE 0 END)          AS items_17,
        SUM(CASE WHEN purchased_at >= '2018-01-01' THEN 1 ELSE 0 END)          AS items_18,
        COUNT(DISTINCT CASE WHEN purchased_at <  '2017-09-01' THEN order_id END) AS orders_17,
        COUNT(DISTINCT CASE WHEN purchased_at >= '2018-01-01' THEN order_id END) AS orders_18
    FROM #Items
    GROUP BY category
)
SELECT TOP 20
    category,
    gmv_17,
    gmv_18,
    gmv_18 - gmv_17                                                                       AS gmv_added_brl,
    CAST(100.0 * (gmv_18 - gmv_17) / SUM(gmv_18 - gmv_17) OVER () AS DECIMAL(5,1))       AS pct_of_all_growth,
    CAST(100.0 * (gmv_18 - gmv_17) / NULLIF(gmv_17, 0) AS DECIMAL(7,1))                   AS gmv_growth_pct,
    CAST(100.0 * (items_18 - items_17) / NULLIF(items_17, 0) AS DECIMAL(7,1))             AS items_growth_pct,
    CAST(100.0 * (orders_18 - orders_17) / NULLIF(orders_17, 0) AS DECIMAL(7,1))          AS orders_growth_pct,
    CAST(gmv_17 / NULLIF(items_17, 0) AS DECIMAL(10,2))                                   AS avg_item_price_17,
    CAST(gmv_18 / NULLIF(items_18, 0) AS DECIMAL(10,2))                                   AS avg_item_price_18,
    CAST(100.0 * ((gmv_18 / NULLIF(items_18, 0)) / NULLIF(gmv_17 / NULLIF(items_17, 0), 0) - 1)
         AS DECIMAL(7,1))                                                                 AS avg_item_price_change_pct
FROM Y
ORDER BY product_gmv DESC;


-- B. Concentration: number of categories, and how many make 80% of GMV
WITH Cat AS
(
    SELECT category, SUM(price) AS product_gmv FROM #Items GROUP BY category
),
Ranked AS
(
    SELECT category,
           ROW_NUMBER() OVER (ORDER BY product_gmv DESC) AS rn,
           SUM(product_gmv) OVER (ORDER BY product_gmv DESC ROWS UNBOUNDED PRECEDING)
             / SUM(product_gmv) OVER () AS cumulative_share
    FROM Cat
)
SELECT
    COUNT(*)                                                        AS categories,
    SUM(CASE WHEN cumulative_share <= 0.80 THEN 1 ELSE 0 END) + 1   AS categories_for_80pct_of_gmv,
    CAST(100.0 * MAX(CASE WHEN rn = 1  THEN cumulative_share END) AS DECIMAL(5,1)) AS top1_pct,
    CAST(100.0 * MAX(CASE WHEN rn = 5  THEN cumulative_share END) AS DECIMAL(5,1)) AS top5_pct,
    CAST(100.0 * MAX(CASE WHEN rn = 10 THEN cumulative_share END) AS DECIMAL(5,1)) AS top10_pct
FROM Ranked;


-- C. May 2018 peak days (7-16 May) vs April 2018: category share of GMV
WITH Win AS
(
    SELECT
        category,
        SUM(CASE WHEN purchase_date BETWEEN '2018-05-07' AND '2018-05-16' THEN price ELSE 0 END) AS gmv_peak,
        SUM(CASE WHEN purchase_date BETWEEN '2018-04-01' AND '2018-04-30' THEN price ELSE 0 END) AS gmv_april
    FROM #Items
    GROUP BY category
)
SELECT TOP 10
    category,
    gmv_peak,
    CAST(100.0 * gmv_peak  / SUM(gmv_peak)  OVER () AS DECIMAL(5,1)) AS pct_of_peak_gmv,
    CAST(100.0 * gmv_april / SUM(gmv_april) OVER () AS DECIMAL(5,1)) AS pct_of_april_gmv
FROM Win
ORDER BY gmv_peak DESC;


-- C2. Equal periods (10 days each): average orders and GMV PER DAY
--     7-16 May 2018 (peak) vs 7-16 Apr 2018 (month before) vs 7-16 May 2017 (year before)
WITH P AS
(
    SELECT
        CASE WHEN purchase_date BETWEEN '2018-05-07' AND '2018-05-16' THEN '1. 7-16 May 2018 (peak)'
             WHEN purchase_date BETWEEN '2018-04-07' AND '2018-04-16' THEN '2. 7-16 Apr 2018'
             WHEN purchase_date BETWEEN '2017-05-07' AND '2017-05-16' THEN '3. 7-16 May 2017'
        END AS period,
        order_id, category, price
    FROM #Items
)
SELECT
    period,
    CAST(COUNT(DISTINCT order_id) / 10.0 AS DECIMAL(10,1))                                   AS avg_orders_per_day,
    CAST(SUM(price) / 10 AS DECIMAL(12,2))                                                   AS avg_gmv_per_day,
    CAST(SUM(CASE WHEN category = 'watches_gifts' THEN price ELSE 0 END) / 10 AS DECIMAL(12,2)) AS watches_gifts_gmv_per_day,
    CAST(100.0 * SUM(CASE WHEN category = 'watches_gifts' THEN price ELSE 0 END) / SUM(price) AS DECIMAL(5,1)) AS watches_gifts_pct
FROM P
WHERE period IS NOT NULL
GROUP BY period
ORDER BY period;


-- D. Customer states (order level)
WITH OrderLevel AS
(
    SELECT order_id, MIN(customer_state) AS customer_state, SUM(price) AS order_gmv
    FROM #Items
    GROUP BY order_id
)
SELECT TOP 12
    customer_state,
    COUNT(*)                                                          AS orders,
    SUM(order_gmv)                                                    AS product_gmv,
    CAST(100.0 * SUM(order_gmv) / SUM(SUM(order_gmv)) OVER () AS DECIMAL(5,1)) AS pct_of_gmv,
    CAST(AVG(order_gmv) AS DECIMAL(12,2))                             AS avg_order_gmv
FROM OrderLevel
GROUP BY customer_state
ORDER BY product_gmv DESC;


-- E. Weekday pattern: AVERAGE per CALENDAR day.
--    A calendar of every date in the window is the denominator, so a date
--    with no orders counts as 0 instead of silently disappearing.
WITH Calendar AS
(
    SELECT DATEADD(DAY, n, CAST('2017-01-01' AS DATE)) AS cal_date
    FROM (SELECT TOP (DATEDIFF(DAY, '2017-01-01', '2018-09-01'))
                 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n
          FROM sys.all_objects A CROSS JOIN sys.all_objects B) N
),
Daily AS
(
    SELECT purchase_date, COUNT(DISTINCT order_id) AS orders, SUM(price) AS product_gmv
    FROM #Items
    GROUP BY purchase_date
),
Filled AS
(
    SELECT C.cal_date,
           COALESCE(D.orders, 0)      AS orders,
           COALESCE(D.product_gmv, 0) AS product_gmv,
           CASE WHEN D.purchase_date IS NULL THEN 1 ELSE 0 END AS zero_order_day
    FROM Calendar C
    LEFT JOIN Daily D ON D.purchase_date = C.cal_date
)
SELECT
    DATENAME(WEEKDAY, cal_date)                      AS weekday,
    COUNT(*)                                         AS calendar_days,
    SUM(zero_order_day)                              AS zero_order_days,
    CAST(AVG(CAST(orders AS DECIMAL(10,2))) AS DECIMAL(10,1)) AS avg_orders_per_day,
    CAST(AVG(product_gmv) AS DECIMAL(12,2))          AS avg_gmv_per_day
FROM Filled
GROUP BY DATENAME(WEEKDAY, cal_date), DATEPART(WEEKDAY, cal_date)
ORDER BY avg_gmv_per_day DESC;


-- F. Time of day (order level, purchase time as recorded in the data)
WITH OrderLevel AS
(
    SELECT DISTINCT order_id, DATEPART(HOUR, purchased_at) AS hr FROM #Items
)
SELECT
    CASE WHEN hr < 6  THEN '1. Night (00-05)'
         WHEN hr < 12 THEN '2. Morning (06-11)'
         WHEN hr < 18 THEN '3. Afternoon (12-17)'
         ELSE              '4. Evening (18-23)' END AS time_band,
    COUNT(*) AS orders,
    CAST(100.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,1)) AS pct_of_orders
FROM OrderLevel
GROUP BY CASE WHEN hr < 6  THEN '1. Night (00-05)'
              WHEN hr < 12 THEN '2. Morning (06-11)'
              WHEN hr < 18 THEN '3. Afternoon (12-17)'
              ELSE              '4. Evening (18-23)' END
ORDER BY time_band;


DROP TABLE #Items;
DROP TABLE #CatRank;
