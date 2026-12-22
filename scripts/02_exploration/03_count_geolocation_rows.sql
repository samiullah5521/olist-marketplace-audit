/*
==========================================================================
 File     : 02_exploration/03_count_geolocation_rows.sql
 Category : Exploration (data volume)
 Purpose  : Confirm that the large geolocation CSV was imported completely.
 When run : Read-only. Returns total_count, the number of rows in
            dbo.olist_geolocation_dataset (expected: 1,000,163).
==========================================================================
*/

SELECT
    COUNT(*) AS total_count
FROM dbo.olist_geolocation_dataset;
