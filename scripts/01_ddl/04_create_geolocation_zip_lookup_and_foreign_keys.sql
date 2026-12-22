/*
==========================================================================
 File     : 01_ddl/04_create_geolocation_zip_lookup_and_foreign_keys.sql
 Category : DDL (lookup table + relationships)
 Purpose  : Link customers and sellers to geolocation by ZIP code prefix.
            The geolocation dataset repeats each ZIP many times (1,000,163
            rows, 19,015 distinct ZIPs), so the ZIP column cannot be its
            primary key. This script builds a lookup table with one row per
            ZIP and links everything to it.
 When run : 1. Creates dbo.geolocation_zip (zip_code_prefix = primary key).
            2. Fills it with one row per ZIP: average lat/lng and the most
               common city/state for that ZIP.
            3. Adds ZIPs used by customers/sellers that are missing from the
               geolocation data (without coordinates).
            4. Adds foreign keys from customers, sellers and
               olist_geolocation_dataset to geolocation_zip.
            Runs in one transaction: if any step fails, nothing is changed.
            Run it only once (CREATE TABLE fails if the table exists).
==========================================================================
*/

SET NOCOUNT ON; SET XACT_ABORT ON;
BEGIN TRAN;

-- One row per ZIP prefix, built from the geolocation data
CREATE TABLE dbo.geolocation_zip (
  zip_code_prefix int NOT NULL CONSTRAINT PK_geolocation_zip PRIMARY KEY,
  geolocation_lat float NULL,
  geolocation_lng float NULL,
  geolocation_city nvarchar(50) NULL,
  geolocation_state nvarchar(50) NULL
);

WITH city_rank AS (
  SELECT geolocation_zip_code_prefix z, geolocation_city, geolocation_state,
         ROW_NUMBER() OVER (PARTITION BY geolocation_zip_code_prefix ORDER BY COUNT(*) DESC, geolocation_city) rn
  FROM dbo.olist_geolocation_dataset
  GROUP BY geolocation_zip_code_prefix, geolocation_city, geolocation_state
), coords AS (
  SELECT geolocation_zip_code_prefix z, AVG(geolocation_lat) lat, AVG(geolocation_lng) lng
  FROM dbo.olist_geolocation_dataset GROUP BY geolocation_zip_code_prefix
)
INSERT dbo.geolocation_zip (zip_code_prefix, geolocation_lat, geolocation_lng, geolocation_city, geolocation_state)
SELECT c.z, c.lat, c.lng, r.geolocation_city, r.geolocation_state
FROM coords c JOIN city_rank r ON r.z = c.z AND r.rn = 1;

-- ZIPs used by customers/sellers that are missing from the geolocation data (no coordinates)
INSERT dbo.geolocation_zip (zip_code_prefix, geolocation_city, geolocation_state)
SELECT x.zip, MIN(x.city), MIN(x.state) FROM (
  SELECT customer_zip_code_prefix zip, customer_city city, customer_state state FROM dbo.customers
  UNION ALL
  SELECT seller_zip_code_prefix, seller_city, seller_state FROM dbo.sellers
) x
WHERE x.zip IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.geolocation_zip g WHERE g.zip_code_prefix = x.zip)
GROUP BY x.zip;

ALTER TABLE dbo.customers WITH CHECK ADD CONSTRAINT FK_customers_geolocation_zip
  FOREIGN KEY (customer_zip_code_prefix) REFERENCES dbo.geolocation_zip(zip_code_prefix);
ALTER TABLE dbo.sellers WITH CHECK ADD CONSTRAINT FK_sellers_geolocation_zip
  FOREIGN KEY (seller_zip_code_prefix) REFERENCES dbo.geolocation_zip(zip_code_prefix);
ALTER TABLE dbo.olist_geolocation_dataset WITH CHECK ADD CONSTRAINT FK_geolocation_dataset_geolocation_zip
  FOREIGN KEY (geolocation_zip_code_prefix) REFERENCES dbo.geolocation_zip(zip_code_prefix);

COMMIT;
