/*
==========================================================================
 File     : 01_ddl/03_add_unique_order_id_and_foreign_keys.sql
 Category : DDL (relationships)
 Purpose  : Connect the order tables to each other as in the data model
            diagram (orders, order_items, order_payments, order_reviews,
            products, sellers).
 When run : 1. Adds a UNIQUE constraint on orders.order_id. The orders
               primary key is (order_id, customer_id), so other tables need
               this to reference order_id alone.
            2. Adds 5 checked foreign keys:
               order_items.order_id     -> orders.order_id
               order_payments.order_id  -> orders.order_id
               order_reviews.order_id   -> orders.order_id
               order_items.product_id   -> products.product_id
               order_items.seller_id    -> sellers.seller_id
            Each step is skipped if the constraint already exists. It fails
            if any child row has no matching parent row.
==========================================================================
*/

IF OBJECT_ID(N'dbo.UQ_orders_order_id', N'UQ') IS NULL
    ALTER TABLE dbo.orders ADD CONSTRAINT UQ_orders_order_id UNIQUE (order_id);
GO

IF OBJECT_ID(N'dbo.FK_order_items_orders', N'F') IS NULL
    ALTER TABLE dbo.order_items WITH CHECK ADD CONSTRAINT FK_order_items_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders(order_id);
GO

IF OBJECT_ID(N'dbo.FK_order_payments_orders', N'F') IS NULL
    ALTER TABLE dbo.order_payments WITH CHECK ADD CONSTRAINT FK_order_payments_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders(order_id);
GO

IF OBJECT_ID(N'dbo.FK_order_reviews_orders', N'F') IS NULL
    ALTER TABLE dbo.order_reviews WITH CHECK ADD CONSTRAINT FK_order_reviews_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders(order_id);
GO

IF OBJECT_ID(N'dbo.FK_order_items_products', N'F') IS NULL
    ALTER TABLE dbo.order_items WITH CHECK ADD CONSTRAINT FK_order_items_products
    FOREIGN KEY (product_id) REFERENCES dbo.products(product_id);
GO

IF OBJECT_ID(N'dbo.FK_order_items_sellers', N'F') IS NULL
    ALTER TABLE dbo.order_items WITH CHECK ADD CONSTRAINT FK_order_items_sellers
    FOREIGN KEY (seller_id) REFERENCES dbo.sellers(seller_id);
GO
