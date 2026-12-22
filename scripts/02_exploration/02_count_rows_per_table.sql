/*
==========================================================================
 File     : 02_exploration/02_count_rows_per_table.sql
 Category : Exploration (data volume)
 Purpose  : Get the row count of every table in one go, to confirm the
            CSV imports loaded fully and to see which tables are largest.
 When run : Read-only. Uses the table metadata (sys.partitions) instead of
            scanning the tables, so it is instant. Returns table_name and
            total_rows, largest table first.
==========================================================================
*/

SELECT
    t.name AS table_name,
    SUM(p.rows) AS total_rows
FROM sys.tables t
JOIN sys.partitions p
    ON t.object_id = p.object_id
WHERE p.index_id IN (0, 1)
GROUP BY t.name
ORDER BY total_rows DESC;
