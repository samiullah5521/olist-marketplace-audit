/*
==========================================================================
 File     : 01_ddl/02_create_customers_table_and_load_csv.sql
 Category : DDL + data load
 Purpose  : Create the customers table (it was missing from the database)
            and load it from olist_customers_dataset.csv, so orders can be
            linked to customers.
 When run : 1. Creates dbo.customers with customer_id as the primary key
               (only if the table does not exist).
            2. Bulk-loads the CSV (99,441 rows) into it.
            3. Adds the foreign key orders.customer_id -> customers.customer_id.
 Note     : Change the CSV path to where the file is on your machine.
            Run the BULK INSERT only once, or it will fail on duplicate keys.
==========================================================================
*/

IF OBJECT_ID(N'dbo.customers', N'U') IS NULL
CREATE TABLE dbo.customers (
    customer_id              NVARCHAR(50)  NOT NULL CONSTRAINT PK_customers PRIMARY KEY,
    customer_unique_id       NVARCHAR(50)  NOT NULL,
    customer_zip_code_prefix INT           NULL,
    customer_city            NVARCHAR(100) NULL,
    customer_state           NVARCHAR(100) NULL
);
GO

BULK INSERT dbo.customers
FROM 'E:\e-commerce analysis\data\olist_customers_dataset.csv'
WITH (
    FORMAT = 'CSV',
    FIRSTROW = 2,
    FIELDQUOTE = '"',
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '0x0a',
    CODEPAGE = '65001',
    TABLOCK
);
GO

IF OBJECT_ID(N'dbo.FK_orders_customers', N'F') IS NULL
    ALTER TABLE dbo.orders WITH CHECK
    ADD CONSTRAINT FK_orders_customers
    FOREIGN KEY (customer_id) REFERENCES dbo.customers(customer_id);
GO
