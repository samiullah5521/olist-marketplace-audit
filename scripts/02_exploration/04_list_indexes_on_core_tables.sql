/*
==========================================================================
 File     : 02_exploration/04_list_indexes_on_core_tables.sql
 Category : Exploration (index inspection)
 Purpose  : See which indexes (primary keys, unique and nonclustered) exist
            on the core tables before adding new ones, so no duplicate
            indexes are created.
 When run : Read-only.
            Query 1: every key column of every index on the 7 core tables,
                     with index type, primary key / unique flags and column
                     order.
            Query 2: a shorter list of table, index and column for the main
                     order, customer and product tables.
==========================================================================
*/

-- Query 1: detailed index list
SELECT
    t.name AS table_name,
    i.name AS index_name,
    i.type_desc AS index_type,
    i.is_primary_key,
    i.is_unique,
    c.name AS indexed_column,
    ic.key_ordinal
FROM sys.tables t
INNER JOIN sys.indexes i
    ON t.object_id = i.object_id
INNER JOIN sys.index_columns ic
    ON i.object_id = ic.object_id
    AND i.index_id = ic.index_id
INNER JOIN sys.columns c
    ON ic.object_id = c.object_id
    AND ic.column_id = c.column_id
WHERE
    t.name IN (
        'orders',
        'order_items',
        'order_payments',
        'order_reviews',
        'customers',
        'products',
        'sellers'
    )
    AND i.index_id > 0
    AND ic.is_included_column = 0
ORDER BY
    t.name,
    i.name,
    ic.key_ordinal;


-- Query 2: short index list
SELECT
    OBJECT_NAME(i.object_id) AS table_name,
    i.name AS index_name,
    c.name AS indexed_column
FROM sys.indexes i
JOIN sys.index_columns ic
    ON i.object_id = ic.object_id
    AND i.index_id = ic.index_id
JOIN sys.columns c
    ON ic.object_id = c.object_id
    AND ic.column_id = c.column_id
WHERE i.object_id IN (
    OBJECT_ID('orders'),
    OBJECT_ID('order_items'),
    OBJECT_ID('order_payments'),
    OBJECT_ID('order_reviews'),
    OBJECT_ID('customers'),
    OBJECT_ID('products')
)
AND i.type > 0
ORDER BY table_name, index_name, ic.key_ordinal;
