/*
==========================================================================
 File     : 01_ddl/05_create_performance_indexes.sql
 Category : DDL (indexes / performance)
 Purpose  : Speed up the joins and GROUP BYs used in the analysis
            (customer, product, seller, payment and review analysis).
 When run : Creates 8 nonclustered indexes on the foreign-key and grouping
            columns. Each index is created only if it does not exist yet.
            Data is not changed; queries that join or filter on these
            columns get faster.
==========================================================================
*/

-- 1. Orders: customer analysis
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_orders_customer_id' AND object_id = OBJECT_ID('orders'))
CREATE NONCLUSTERED INDEX IX_orders_customer_id
ON orders(customer_id);
GO

-- 2. Order Items: order joins
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_order_items_order_id' AND object_id = OBJECT_ID('order_items'))
CREATE NONCLUSTERED INDEX IX_order_items_order_id
ON order_items(order_id);
GO

-- 3. Order Items: product analysis
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_order_items_product_id' AND object_id = OBJECT_ID('order_items'))
CREATE NONCLUSTERED INDEX IX_order_items_product_id
ON order_items(product_id);
GO

-- 4. Order Items: seller analysis
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_order_items_seller_id' AND object_id = OBJECT_ID('order_items'))
CREATE NONCLUSTERED INDEX IX_order_items_seller_id
ON order_items(seller_id);
GO

-- 5. Payments: order joins
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_order_payments_order_id' AND object_id = OBJECT_ID('order_payments'))
CREATE NONCLUSTERED INDEX IX_order_payments_order_id
ON order_payments(order_id);
GO

-- 6. Reviews: order joins
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_order_reviews_order_id' AND object_id = OBJECT_ID('order_reviews'))
CREATE NONCLUSTERED INDEX IX_order_reviews_order_id
ON order_reviews(order_id);
GO

-- 7. Customers: repeat customer analysis
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_customers_unique_id' AND object_id = OBJECT_ID('customers'))
CREATE NONCLUSTERED INDEX IX_customers_unique_id
ON customers(customer_unique_id);
GO

-- 8. Products: category analysis
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_products_category' AND object_id = OBJECT_ID('products'))
CREATE NONCLUSTERED INDEX IX_products_category
ON products(product_category_name);
GO
