/*
==========================================================================
 File     : 01_ddl/01_create_olist_tables_with_constraints.sql
 Category : DDL (schema definition)
 Purpose  : Define the core Olist e-commerce tables (customers, orders,
            order_reviews, order_payments, products, sellers, order_items,
            geolocation) with data types, primary keys, CHECK constraints
            and the foreign keys from the data model diagram.
 When run : Creates each table only if it does not exist yet (IF OBJECT_ID
            ... IS NULL), then adds each foreign key only if it is missing.
            Safe to run more than once; existing tables and data are not
            changed.
 Note     : The live database stores geolocation in
            dbo.olist_geolocation_dataset; this script would create a new,
            empty dbo.geolocation table if it is missing.
==========================================================================
*/

IF OBJECT_ID(N'dbo.customers', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.customers (
        customer_id VARCHAR(32) NOT NULL,
        customer_unique_id VARCHAR(32) NOT NULL,
        customer_zip_code_prefix VARCHAR(10) NOT NULL,
        customer_city NVARCHAR(100) NOT NULL,
        customer_state CHAR(2) NOT NULL,
        CONSTRAINT PK_customers PRIMARY KEY (customer_id)
    );
END;
GO

IF OBJECT_ID(N'dbo.orders', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.orders (
        order_id VARCHAR(32) NOT NULL,
        customer_id VARCHAR(32) NOT NULL,
        order_status VARCHAR(20) NOT NULL,
        order_purchase_timestamp DATETIME2(0) NOT NULL,
        order_approved_at DATETIME2(0) NULL,
        order_delivered_carrier_date DATETIME2(0) NULL,
        order_delivered_customer_date DATETIME2(0) NULL,
        order_estimated_delivery_date DATETIME2(0) NOT NULL,
        CONSTRAINT PK_orders PRIMARY KEY (order_id)
    );
END;
GO

IF OBJECT_ID(N'dbo.order_reviews', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.order_reviews (
        review_id VARCHAR(32) NOT NULL,
        order_id VARCHAR(32) NOT NULL,
        review_score TINYINT NOT NULL,
        review_comment_title NVARCHAR(255) NULL,
        review_comment_message NVARCHAR(MAX) NULL,
        review_creation_date DATETIME2(0) NOT NULL,
        review_answer_timestamp DATETIME2(0) NULL,
        CONSTRAINT PK_order_reviews PRIMARY KEY (review_id),
        CONSTRAINT CK_order_reviews_review_score CHECK (review_score BETWEEN 1 AND 5)
    );
END;
GO

IF OBJECT_ID(N'dbo.order_payments', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.order_payments (
        order_id VARCHAR(32) NOT NULL,
        payment_sequential SMALLINT NOT NULL,
        payment_type VARCHAR(20) NOT NULL,
        payment_installments TINYINT NOT NULL,
        payment_value DECIMAL(12, 2) NOT NULL,
        CONSTRAINT PK_order_payments PRIMARY KEY (order_id, payment_sequential),
        CONSTRAINT CK_order_payments_sequential CHECK (payment_sequential >= 1),
        CONSTRAINT CK_order_payments_installments CHECK (payment_installments >= 1)
    );
END;
GO

IF OBJECT_ID(N'dbo.products', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.products (
        product_id VARCHAR(32) NOT NULL,
        product_category_name NVARCHAR(100) NULL,
        product_name_lenght SMALLINT NULL,
        product_description_lenght INT NULL,
        product_photos_qty TINYINT NULL,
        product_weight_g INT NULL,
        product_length_cm INT NULL,
        product_height_cm INT NULL,
        product_width_cm INT NULL,
        CONSTRAINT PK_products PRIMARY KEY (product_id)
    );
END;
GO

IF OBJECT_ID(N'dbo.sellers', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.sellers (
        seller_id VARCHAR(32) NOT NULL,
        seller_zip_code_prefix VARCHAR(10) NOT NULL,
        seller_city NVARCHAR(100) NOT NULL,
        seller_state CHAR(2) NOT NULL,
        CONSTRAINT PK_sellers PRIMARY KEY (seller_id)
    );
END;
GO

IF OBJECT_ID(N'dbo.order_items', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.order_items (
        order_id VARCHAR(32) NOT NULL,
        order_item_id SMALLINT NOT NULL,
        product_id VARCHAR(32) NOT NULL,
        seller_id VARCHAR(32) NOT NULL,
        shipping_limit_date DATETIME2(0) NOT NULL,
        price DECIMAL(12, 2) NOT NULL,
        freight_value DECIMAL(12, 2) NOT NULL,
        CONSTRAINT PK_order_items PRIMARY KEY (order_id, order_item_id),
        CONSTRAINT CK_order_items_price CHECK (price >= 0),
        CONSTRAINT CK_order_items_freight_value CHECK (freight_value >= 0)
    );
END;
GO

IF OBJECT_ID(N'dbo.geolocation', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.geolocation (
        geolocation_id INT IDENTITY(1,1) NOT NULL,
        geolocation_zip_code_prefix VARCHAR(10) NOT NULL,
        geolocation_lat DECIMAL(18, 15) NOT NULL,
        geolocation_lng DECIMAL(18, 15) NOT NULL,
        geolocation_city NVARCHAR(100) NOT NULL,
        geolocation_state CHAR(2) NOT NULL,
        CONSTRAINT PK_geolocation PRIMARY KEY (geolocation_id)
    );
END;
GO

-- Add the relationships shown in the diagram.
IF OBJECT_ID(N'dbo.FK_orders_customers', N'F') IS NULL
    ALTER TABLE dbo.orders
    ADD CONSTRAINT FK_orders_customers
    FOREIGN KEY (customer_id) REFERENCES dbo.customers(customer_id);
GO

IF OBJECT_ID(N'dbo.FK_order_reviews_orders', N'F') IS NULL
    ALTER TABLE dbo.order_reviews
    ADD CONSTRAINT FK_order_reviews_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders(order_id);
GO

IF OBJECT_ID(N'dbo.FK_order_payments_orders', N'F') IS NULL
    ALTER TABLE dbo.order_payments
    ADD CONSTRAINT FK_order_payments_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders(order_id);
GO

IF OBJECT_ID(N'dbo.FK_order_items_orders', N'F') IS NULL
    ALTER TABLE dbo.order_items
    ADD CONSTRAINT FK_order_items_orders
    FOREIGN KEY (order_id) REFERENCES dbo.orders(order_id);
GO

IF OBJECT_ID(N'dbo.FK_order_items_products', N'F') IS NULL
    ALTER TABLE dbo.order_items
    ADD CONSTRAINT FK_order_items_products
    FOREIGN KEY (product_id) REFERENCES dbo.products(product_id);
GO

IF OBJECT_ID(N'dbo.FK_order_items_sellers', N'F') IS NULL
    ALTER TABLE dbo.order_items
    ADD CONSTRAINT FK_order_items_sellers
    FOREIGN KEY (seller_id) REFERENCES dbo.sellers(seller_id);
GO