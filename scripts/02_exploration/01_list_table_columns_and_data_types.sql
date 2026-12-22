/*
==========================================================================
 File     : 02_exploration/01_list_table_columns_and_data_types.sql
 Category : Exploration (schema inspection)
 Purpose  : Phase 1 - see every table, its columns and their data types
            before any cleaning or modelling.
 When run : Read-only. Returns one row per column (table name, column
            position, column name, data type), ordered by table and column
            position.
==========================================================================
*/

SELECT
    TABLE_NAME,
    ORDINAL_POSITION,
    COLUMN_NAME,
    DATA_TYPE
FROM INFORMATION_SCHEMA.COLUMNS
ORDER BY
    TABLE_NAME,
    ORDINAL_POSITION;
