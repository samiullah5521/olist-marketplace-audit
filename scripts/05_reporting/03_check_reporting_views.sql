/*
==========================================================================
 File     : 05_reporting/03_check_reporting_views.sql
 Category : Reporting layer check (Phase 8)
 Purpose  : Prove the rpt views give the SAME numbers as the analysis
            files, before Power BI is built on them. Each row shows the
            view's value next to the expected value from the findings.
 When run : Read-only. Takes a few minutes on this laptop.
==========================================================================
*/

SET NOCOUNT ON;

IF OBJECT_ID('tempdb..#VO') IS NOT NULL DROP TABLE #VO;
SELECT * INTO #VO FROM rpt.v_orders;

WITH Checks AS
(
    SELECT 'Orders (Phase 5)'                   AS check_name, CAST(COUNT(*) AS DECIMAL(18,2)) AS view_value, CAST(97910 AS DECIMAL(18,2)) AS expected FROM #VO
    UNION ALL SELECT 'Orders with items (Phase 3)',  COUNT(*), 97905 FROM #VO WHERE items > 0
    UNION ALL SELECT 'Product GMV (Phase 3)',        SUM(product_gmv), 13449529.68 FROM #VO
    UNION ALL SELECT 'Freight charged (Phase 7)',    SUM(freight_charged), 2234177.06 FROM #VO
    UNION ALL SELECT 'Delivered base (Phase 4)',     COUNT(*), 96203 FROM #VO WHERE order_status = 'delivered' AND is_delivered = 1
    UNION ALL SELECT 'Late orders (Phase 4)',        SUM(is_late), 6531 FROM #VO WHERE order_status = 'delivered' AND is_delivered = 1
    UNION ALL SELECT 'Multi-seller orders (Phase 4, delivered)', SUM(is_multi_seller), 1272 FROM #VO WHERE order_status = 'delivered' AND is_delivered = 1
    UNION ALL SELECT 'Customers (Phase 5)',          COUNT(DISTINCT customer_unique_id), 94707 FROM #VO
    UNION ALL SELECT 'Items (Phase 7)',              (SELECT COUNT(*) FROM rpt.v_items), 111752
    UNION ALL SELECT 'Items freight > price (Phase 7)', (SELECT SUM(freight_over_price) FROM rpt.v_items), 4097
    UNION ALL SELECT 'RFM customers (Phase 5)',      (SELECT COUNT(*) FROM rpt.v_customer_rfm), 94707
    UNION ALL SELECT 'RFM repeat customers (Phase 5)', (SELECT COUNT(*) FROM rpt.v_customer_rfm WHERE orders >= 2), 2875
    UNION ALL SELECT 'RFM lost big spenders (Phase 5)', (SELECT COUNT(*) FROM rpt.v_customer_rfm WHERE segment = '6. Lost big spenders'), 13968
    UNION ALL SELECT 'Sellers (Phase 4)',            (SELECT COUNT(*) FROM rpt.v_seller_scorecard), 2945
    UNION ALL SELECT 'Problem sellers (Phase 4)',    (SELECT COUNT(*) FROM rpt.v_seller_scorecard WHERE tier = '3. Problem'), 74
    UNION ALL SELECT 'Cohort customers (Phase 6)',   (SELECT SUM(cohort_customers) FROM rpt.v_cohort_retention WHERE month_k = 0), 94697
    UNION ALL SELECT 'Month-1 active % (Phase 6: 0.48)', (SELECT CAST(100.0 * SUM(active_customers) / SUM(cohort_customers) AS DECIMAL(5,2)) FROM rpt.v_cohort_retention WHERE month_k = 1), 0.48
    UNION ALL SELECT 'Complaint labels: Non-delivery (Phase 2)', (SELECT COUNT(*) FROM rpt.review_complaints WHERE category = 'Non-delivery'), 3130
)
SELECT check_name, view_value, expected,
       CASE WHEN view_value = expected THEN 'OK' ELSE 'DIFFERENT' END AS result
FROM Checks;

-- Negative reviews: total and with text (Phase 2: 14,396 negative, 10,758 with text)
SELECT COUNT(*) AS negative_reviews, SUM(has_text) AS with_text FROM rpt.v_negative_reviews;

DROP TABLE #VO;
