/*
==========================================================================
 File     : 03_validation/06_verify_created_indexes.sql
 Category : Validation (after DDL)
 Purpose  : Confirm that the indexes from 01_ddl/05_create_performance_indexes.sql
            were created.
 When run : Read-only. Lists every index whose name starts with IX_, with
            its table and index type. Expect the 8 IX_ indexes.
==========================================================================
*/

SELECT
    OBJECT_NAME(i.object_id) AS table_name,
    i.name AS index_name,
    i.type_desc AS index_type
FROM sys.indexes i
WHERE i.name LIKE 'IX_%'
ORDER BY table_name, index_name;
