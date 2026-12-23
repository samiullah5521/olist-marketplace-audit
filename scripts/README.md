# SQL Scripts: Olist E-Commerce Analysis (SQL Server)

All SQL used in this project, grouped by purpose. Run the scripts in the
database that holds the Olist tables. Folders and files are numbered in run
order. Every file starts with a comment block that explains its purpose and
what happens when you run it.

## 01_ddl: schema, relationships and indexes (these change the database)

| File | What it does |
|---|---|
| `00_create_and_load_raw_tables.sql` | **Start here to rebuild:** creates 8 raw tables with the live schema and loads them from the CSVs, then checks the row counts. Run in a new, empty database, then run 02–05 |
| `01_create_olist_tables_with_constraints.sql` | **Reference design, skip it when rebuilding** (stricter types than the live database). Creates the core tables with data types, primary keys, CHECK constraints and foreign keys (only if they do not exist yet) |
| `02_create_customers_table_and_load_csv.sql` | Creates `customers`, bulk-loads it from the CSV and links `orders` to it |
| `03_add_unique_order_id_and_foreign_keys.sql` | Makes `orders.order_id` unique and adds the 5 order/product/seller foreign keys |
| `04_create_geolocation_zip_lookup_and_foreign_keys.sql` | Builds a one-row-per-ZIP lookup table and links customers, sellers and geolocation to it |
| `05_create_performance_indexes.sql` | Adds 8 nonclustered indexes on join and grouping columns |

## 02_exploration: understand the data (read-only)

| File | What it does |
|---|---|
| `01_list_table_columns_and_data_types.sql` | Lists every table's columns and data types |
| `02_count_rows_per_table.sql` | Row count of every table, from metadata |
| `03_count_geolocation_rows.sql` | Confirms the geolocation import is complete |
| `04_list_indexes_on_core_tables.sql` | Shows the existing indexes and keys on the core tables |

## 03_validation: data quality checks (read-only)

| File | What it does |
|---|---|
| `01_check_candidate_primary_key_duplicates.sql` | Checks that each table's candidate primary key is unique |
| `02_find_duplicate_review_ids.sql` | Lists `review_id`s that appear more than once |
| `03_profile_review_id_and_order_id_uniqueness.sql` | Tests whether `(review_id, order_id)` can be the reviews key |
| `04_count_orders_with_multiple_reviews.sql` | Counts orders with more than one review, and the distribution |
| `05_list_orders_with_multiple_reviews.sql` | Shows the review rows of orders with multiple reviews |
| `06_verify_created_indexes.sql` | Confirms the `IX_` indexes were created |
| `07_check_negative_review_comment_availability.sql` | How many negative reviews have a title, a message, both or neither |

## 04_analysis: business questions (read-only)

| File | What it does |
|---|---|
| `01_review_score_distribution.sql` | Number and percentage of reviews for each score from 1 to 5 |
| `02_review_sentiment_summary.sql` | Total reviews, average score, and positive / neutral / negative counts |
| `03_latest_negative_reviews.sql` | The 20 newest negative (score 1 or 2) reviews |
| `04_negative_reviews_with_and_without_comments.sql` | How many negative reviews have a written comment |
| `05_random_sample_negative_review_comments.sql` | 30 random negative review comments, for finding complaint themes |
| `06_negative_review_complaint_categories.sql` | Counts negative reviews by complaint type (delivery, missing items, product, quality, service, refund) |
| `07_sample_undelivered_order_complaints.sql` | 20 random "order never arrived" complaints |
| `08_count_complaints_per_category_first_pass.sql` | First-pass counts for 5 complaint types using specific keywords |
| `09_sample_reviews_per_complaint_category.sql` | 30 random reviews per complaint type, for a manual accuracy check |
| `10_complaint_category_validation_report.sql` | Final complaint counts per category, shown next to the manual accuracy results |
| `11_count_uncategorized_negative_reviews.sql` | Negative reviews with a message that match no complaint category |
| `12_sample_uncategorized_negative_reviews.sql` | 100 uncategorized negative reviews, read to find missing complaint types |
| `13_count_new_complaint_categories_in_uncategorized.sql` | First-pass counts for 6 new categories among the uncategorized reviews |
| `14_sample_reviews_per_new_complaint_category.sql` | 10 example reviews per new category, for a manual accuracy check |
| `15_refine_invoice_and_shipping_keywords.sql` | Refined invoice and shipping-cost keywords, with 20 examples each |
| `16_final_new_complaint_category_counts.sql` | Final counts for the 6 new categories (refined keywords), plus overall coverage |
| `17_complaint_classification_v2_with_late_delivery.sql` | Classification v2 (replaced by v3 and v4): 12 categories including Late Delivery, partial deliveries and "veio errado"; counts and coverage |
| `18_refine_invoice_and_shipping_rules.sql` | Invoice and Shipping Cost rules as "mention + problem phrase"; counts, flagged examples and possibly missed examples |
| `19_invoice_and_shipping_rules_v2_before_after.sql` | Fixes found in file 18 (the `nfe` substring bug, loose freight patterns, bare "taxa de entrega"); old vs new rule comparison |
| `20_explore_last_mile_pickup_complaints.sql` | New Last-mile failure signal: paid for delivery but had to collect at the post office; counts per pickup phrase and every matching comment |
| `21_complaint_classification_v3_with_last_mile.sql` | Classification v3 (replaced by v4): 13 categories, fixed Invoice and Shipping rules, plus Last-mile Failure; counts and coverage |
| `22_profile_uncategorized_negative_reviews.sql` | What is in the uncategorized 46%: comment length, most frequent words and word pairs, and delivery facts vs categorized reviews |
| `23_test_candidate_rules_for_missed_complaints.sql` | Tests 60 candidate keywords for the missed complaints: matches, new matches, an order-data check (% not delivered / late) against v3 benchmarks, 4 examples each, and the upper bound if all were adopted |
| `24_complaint_classification_v4.sql` | **Final classification (v4), used in the findings and the dashboard:** v3 plus the keywords that passed file 23, and a fact-based delivery signal from the orders table; text coverage, text + facts groups, and examples of what is still unexplained |
| `25_revenue_definition_and_reconciliation.sql` | **Phase 3, step 1:** profiles order_items and order_payments, shows which order statuses carry money, reconciles items vs payments per order, compares candidate revenue totals, and counts orders per month to find incomplete months |
| `26_monthly_product_gmv_trend.sql` | **Phase 3, step 2:** monthly Product GMV, orders, freight, average and median order GMV and month-over-month growth (Jan 2017 to Aug 2018); Jan–Aug 2018 vs 2017; growth split into orders vs order size; top 10 days |
| `27_gmv_by_category_state_and_season.sql` | **Phase 3, step 3:** Product GMV by category (top 20, growth, 80% concentration, May 2018 peak), by customer state, by weekday and by time of day |
| `28_delivery_performance_and_review_impact.sql` | **Phase 4, step 1:** delivery days vs promise, % late, stage times, seller hand-over deadline, monthly trend, customer states, lateness vs review score, same-state vs cross-state |
| `29_seller_scorecard.sql` | **Phase 4, step 2:** one scorecard per seller (orders, GMV, % late, % missed deadline, review), seller tiers, biggest and worst sellers, concentration of late orders |
| `30_rfm_customer_segments.sql` | **Phase 5:** RFM per customer_unique_id: repeat rate, recency and spend spread, 7 rule-based segments, time to 2nd order, and repeat rate by first-order experience (review, late delivery, value, category) |
| `31_cohort_retention.sql` | **Phase 6:** monthly cohorts by first-ever order: cohort size and first-order profile, retention matrix (month 0-12, unseen months blank), 90/180-day return per cohort, late vs on-time first order, weighted retention curve, revenue from returns |
| `32_freight_and_opportunities.sql` | **Phase 7:** freight vs price (freight > price, and average freight by price band), freight share vs reviews (also on-time only), categories, weight x route, small orders, free-shipping threshold scenario, installments. States what cost data is missing (no profit) |

## 05_reporting: data for the Power BI dashboard (Phase 8)

| File | What it does |
|---|---|
| `01_create_reporting_views.sql` | Creates schema `rpt` and 6 views (orders, items, customer RFM, seller scorecard, cohort retention, negative reviews) using the same rules as the analysis files. Safe to rerun; changes no existing table |
| `02_persist_complaint_categories.sql` | Saves the Phase 2 v4 complaint labels in table `rpt.review_complaints` (review_id, category); the rules are copied unchanged from file 24. Takes several minutes |
| `03_check_reporting_views.sql` | Compares each view with the numbers in the findings notes (OK / DIFFERENT), read-only |
| `04_materialize_reporting_tables.sql` | Saves each view as a plain table (`rpt.fact_orders`, `fact_items`, `dim_customer_rfm`, `dim_seller_scorecard`, `fact_cohort_retention`, `fact_negative_reviews`). **Power BI loads these tables**, not the views: loading the views made every query wait for memory on this laptop |

## Data model

`orders` is the central table. `order_items`, `order_payments` and
`order_reviews` link to it by `order_id`. `order_items` links to `products`
and `sellers`, and `orders` links to `customers`. Customers, sellers and
geolocation link by ZIP code through `geolocation_zip`.
