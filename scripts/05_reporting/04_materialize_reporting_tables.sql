/*
==========================================================================
 File     : 05_reporting/04_materialize_reporting_tables.sql
 Category : Reporting layer (Phase 8)
 Purpose  : Save each rpt view as a plain TABLE, so Power BI only reads
            finished rows instead of running the heavy view logic (window
            functions over all orders) during every refresh.
            Why: on this 7.7 GB laptop, Power BI loading the 6 views at
            once left every query waiting for memory (RESOURCE_SEMAPHORE)
            for 5+ minutes. Plain tables need almost no memory to read.
              rpt.v_orders            -> rpt.fact_orders
              rpt.v_items             -> rpt.fact_items
              rpt.v_customer_rfm      -> rpt.dim_customer_rfm
              rpt.v_seller_scorecard  -> rpt.dim_seller_scorecard
              rpt.v_cohort_retention  -> rpt.fact_cohort_retention
              rpt.v_negative_reviews  -> rpt.fact_negative_reviews
            (rpt.review_complaints is already a table, from file 02.)
            Table names differ from the base tables on purpose (fact_/dim_):
            a table named rpt.orders once hijacked dbo.orders inside the views.
 Rules    : Unchanged: the tables are exact copies of the views. The views
            stay as the single place where the rules live; rerun this file
            after changing a view or reloading data.
 When run : Drops and recreates only these 6 rpt tables, one at a time.
            Takes several minutes. Run file 01 first.
==========================================================================
*/

SET NOCOUNT ON;

DROP TABLE IF EXISTS rpt.fact_orders;
SELECT * INTO rpt.fact_orders FROM rpt.v_orders;
ALTER TABLE rpt.fact_orders ALTER COLUMN order_id NVARCHAR(50) NOT NULL;
ALTER TABLE rpt.fact_orders ADD CONSTRAINT PK_rpt_fact_orders PRIMARY KEY (order_id);
PRINT 'rpt.fact_orders done';
GO

DROP TABLE IF EXISTS rpt.fact_items;
SELECT * INTO rpt.fact_items FROM rpt.v_items;
PRINT 'rpt.fact_items done';
GO

DROP TABLE IF EXISTS rpt.dim_customer_rfm;
SELECT * INTO rpt.dim_customer_rfm FROM rpt.v_customer_rfm;
PRINT 'rpt.dim_customer_rfm done';
GO

DROP TABLE IF EXISTS rpt.dim_seller_scorecard;
SELECT * INTO rpt.dim_seller_scorecard FROM rpt.v_seller_scorecard;
PRINT 'rpt.dim_seller_scorecard done';
GO

DROP TABLE IF EXISTS rpt.fact_cohort_retention;
SELECT * INTO rpt.fact_cohort_retention FROM rpt.v_cohort_retention;
PRINT 'rpt.fact_cohort_retention done';
GO

DROP TABLE IF EXISTS rpt.fact_negative_reviews;
SELECT * INTO rpt.fact_negative_reviews FROM rpt.v_negative_reviews;
PRINT 'rpt.fact_negative_reviews done';
GO

-- Quick check: row counts and the two money totals
SELECT 'orders' AS tbl, COUNT(*) AS row_count, SUM(product_gmv) AS product_gmv, SUM(freight_charged) AS freight FROM rpt.fact_orders
UNION ALL SELECT 'items',            COUNT(*), SUM(price), SUM(freight_charged) FROM rpt.fact_items
UNION ALL SELECT 'customer_rfm',     COUNT(*), SUM(monetary), NULL FROM rpt.dim_customer_rfm
UNION ALL SELECT 'seller_scorecard', COUNT(*), SUM(gmv), NULL FROM rpt.dim_seller_scorecard
UNION ALL SELECT 'cohort_retention', COUNT(*), NULL, NULL FROM rpt.fact_cohort_retention
UNION ALL SELECT 'negative_reviews', COUNT(*), NULL, NULL FROM rpt.fact_negative_reviews
UNION ALL SELECT 'review_complaints',COUNT(*), NULL, NULL FROM rpt.review_complaints;
