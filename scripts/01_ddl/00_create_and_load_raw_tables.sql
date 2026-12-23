/*
==========================================================================
 File     : 01_ddl/00_create_and_load_raw_tables.sql
 Category : DDL + data load (START HERE to rebuild the database)
 Purpose  : Create the 8 raw tables with the same columns, types and primary
            keys as the live database, and load them from the Kaggle CSVs.
            (The customers table is created and loaded by file 02.)
 Why      : The original tables were imported by hand with the SSMS import
            wizard, so the repository had no script for this step.
 When run : Run once in a NEW, EMPTY database, then run 02, 03, 04 and 05.
            Skip file 01: it is a stricter reference design of the same
            model, not the schema the analysis runs on.
 Note     : Replace E:\e-commerce analysis\data\ (Ctrl+H) with your CSV
            folder. The SQL Server service must be able to read it.
            price, freight and payment_value are FLOAT as in the original
            import; every analysis file casts them to DECIMAL(12,2).
==========================================================================
*/

SET NOCOUNT ON;
GO

CREATE TABLE dbo.orders (
    order_id                      NVARCHAR(50) NOT NULL,
    customer_id                   NVARCHAR(50) NOT NULL,
    order_status                  NVARCHAR(50) NULL,
    order_purchase_timestamp      DATETIME2 NULL,
    order_approved_at             DATETIME2 NULL,
    order_delivered_carrier_date  DATETIME2 NULL,
    order_delivered_customer_date DATETIME2 NULL,
    order_estimated_delivery_date DATETIME2 NULL,
    CONSTRAINT PK_orders PRIMARY KEY (order_id, customer_id)
);
BULK INSERT dbo.orders
FROM 'E:\e-commerce analysis\data\olist_orders_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
      ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);
GO

CREATE TABLE dbo.order_items (
    order_id            NVARCHAR(50) NULL,
    order_item_id       TINYINT NULL,
    product_id          NVARCHAR(50) NULL,
    seller_id           NVARCHAR(50) NULL,
    shipping_limit_date DATETIME2 NULL,
    price               FLOAT NULL,
    freight_value       FLOAT NULL
);
BULK INSERT dbo.order_items
FROM 'E:\e-commerce analysis\data\olist_order_items_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
      ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);
GO

CREATE TABLE dbo.order_payments (
    order_id             NVARCHAR(50) NULL,
    payment_sequential   TINYINT NULL,
    payment_type         NVARCHAR(50) NULL,
    payment_installments TINYINT NULL,
    payment_value        FLOAT NULL
);
BULK INSERT dbo.order_payments
FROM 'E:\e-commerce analysis\data\olist_order_payments_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
      ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);
GO

CREATE TABLE dbo.order_reviews (
    review_id               NVARCHAR(50) NOT NULL,
    order_id                NVARCHAR(50) NOT NULL,
    review_score            TINYINT NOT NULL,
    review_comment_title    NVARCHAR(50) NULL,
    review_comment_message  NVARCHAR(250) NULL,
    review_creation_date    DATETIME2 NOT NULL,
    review_answer_timestamp DATETIME2 NOT NULL,
    CONSTRAINT PK_order_reviews PRIMARY KEY (review_id, order_id)
);
BULK INSERT dbo.order_reviews
FROM 'E:\e-commerce analysis\data\olist_order_reviews_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
      ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK);
GO

CREATE TABLE dbo.products (
    product_id                 NVARCHAR(50) NOT NULL,
    product_category_name      NVARCHAR(50) NULL,
    product_name_lenght        TINYINT NULL,
    product_description_lenght SMALLINT NULL,
    product_photos_qty         INT NULL,
    product_weight_g           INT NULL,
    product_length_cm          TINYINT NULL,
    product_height_cm          TINYINT NULL,
    product_width_cm           TINYINT NULL,
    CONSTRAINT PK_products PRIMARY KEY (product_id)
);
BULK INSERT dbo.products
FROM 'E:\e-commerce analysis\data\olist_products_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
      ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);
GO

CREATE TABLE dbo.sellers (
    seller_id              NVARCHAR(50) NOT NULL,
    seller_zip_code_prefix INT NOT NULL,
    seller_city            NVARCHAR(50) NOT NULL,
    seller_state           NVARCHAR(50) NOT NULL,
    CONSTRAINT PK_sellers PRIMARY KEY (seller_id)
);
BULK INSERT dbo.sellers
FROM 'E:\e-commerce analysis\data\olist_sellers_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
      ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);
GO

-- column1 = Portuguese name, column2 = English name (names from the original import)
CREATE TABLE dbo.product_category_name_translation (
    column1 NVARCHAR(50) NOT NULL,
    column2 NVARCHAR(50) NOT NULL
);
BULK INSERT dbo.product_category_name_translation
FROM 'E:\e-commerce analysis\data\product_category_name_translation.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
      ROWTERMINATOR = '0x0d0a', CODEPAGE = '65001', TABLOCK);
GO

CREATE TABLE dbo.olist_geolocation_dataset (
    geolocation_zip_code_prefix INT NULL,
    geolocation_lat             FLOAT NULL,
    geolocation_lng             FLOAT NULL,
    geolocation_city            NVARCHAR(50) NULL,
    geolocation_state           NVARCHAR(50) NULL
);
BULK INSERT dbo.olist_geolocation_dataset
FROM 'E:\e-commerce analysis\data\olist_geolocation_dataset.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDQUOTE = '"', FIELDTERMINATOR = ',',
      ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);
GO

-- Check: every row count must match the CSV
SELECT table_name, row_count, expected,
       CASE WHEN row_count = expected THEN 'OK' ELSE 'DIFFERENT' END AS result
FROM (
    SELECT 'orders' AS table_name, COUNT(*) AS row_count, 99441 AS expected FROM dbo.orders
    UNION ALL SELECT 'order_items' AS table_name, COUNT(*) AS row_count, 112650 AS expected FROM dbo.order_items
    UNION ALL SELECT 'order_payments' AS table_name, COUNT(*) AS row_count, 103886 AS expected FROM dbo.order_payments
    UNION ALL SELECT 'order_reviews' AS table_name, COUNT(*) AS row_count, 99224 AS expected FROM dbo.order_reviews
    UNION ALL SELECT 'products' AS table_name, COUNT(*) AS row_count, 32951 AS expected FROM dbo.products
    UNION ALL SELECT 'sellers' AS table_name, COUNT(*) AS row_count, 3095 AS expected FROM dbo.sellers
    UNION ALL SELECT 'product_category_name_translation' AS table_name, COUNT(*) AS row_count, 71 AS expected FROM dbo.product_category_name_translation
    UNION ALL SELECT 'olist_geolocation_dataset' AS table_name, COUNT(*) AS row_count, 1000163 AS expected FROM dbo.olist_geolocation_dataset
) X;
