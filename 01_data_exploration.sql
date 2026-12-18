/* ============================================================================
   Project: Global Stock Exchanges (S&P Global DUNL reference data)
   Script:  01_data_exploration.sql
   Purpose: Confirm imported tables and row counts before checking columns/keys.
   ============================================================================ */

-- Step 1: Verify all three source tables loaded and check row counts.
SELECT 'global_equity_close_price' AS table_name, COUNT(*) AS row_count
FROM dbo.global_equity_close_price
UNION ALL
SELECT 'currency', COUNT(*)
FROM dbo.currency
UNION ALL
SELECT 'withholding_tax_rates', COUNT(*)
FROM dbo.withholding_tax_rates;

-- Step 2: Inspect column names, data types, and nullability for all three tables.
SELECT
    TABLE_NAME,
    ORDINAL_POSITION,
    COLUMN_NAME,
    DATA_TYPE,
    CHARACTER_MAXIMUM_LENGTH,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
  AND TABLE_NAME IN ('global_equity_close_price', 'currency', 'withholding_tax_rates')
ORDER BY TABLE_NAME, ORDINAL_POSITION;

-- Step 3: Audit ID uniqueness and key completeness to prevent silent fan-out or
-- dropped records when joining reference tables in downstream analysis.
SELECT
    'currency' AS table_name,
    COUNT(*) AS total_rows,
    COUNT(DISTINCT ID) AS distinct_ids,
    SUM(CASE WHEN countryRegion IS NULL OR LTRIM(RTRIM(countryRegion)) = '' THEN 1 ELSE 0 END) AS missing_country_region
FROM dbo.currency
UNION ALL
SELECT
    'global_equity_close_price',
    COUNT(*),
    COUNT(DISTINCT ID),
    SUM(CASE WHEN countryRegion IS NULL OR LTRIM(RTRIM(countryRegion)) = '' THEN 1 ELSE 0 END)
FROM dbo.global_equity_close_price
UNION ALL
SELECT
    'withholding_tax_rates',
    COUNT(*),
    COUNT(DISTINCT ID),
    SUM(CASE WHEN taxRateType IS NULL OR LTRIM(RTRIM(taxRateType)) = '' THEN 1 ELSE 0 END)
FROM dbo.withholding_tax_rates;

-- Step 4: Inspect currency rows missing countryRegion to confirm whether they
-- are supranational/legacy codes (e.g., EUR, XDR) before joining on region.
SELECT
    ID,
    currencyCode,
    currencyLabel,
    countryRegion
FROM dbo.currency
WHERE countryRegion IS NULL
   OR LTRIM(RTRIM(countryRegion)) = ''
ORDER BY currencyCode;

-- Step 5: Preview sample records from each table to confirm exact column names,
-- region text formatting, and tax rate scale (percentage vs. decimal) prior to joins.
SELECT TOP 5 * FROM dbo.global_equity_close_price;
SELECT TOP 5 * FROM dbo.currency;
SELECT TOP 5 * FROM dbo.withholding_tax_rates;
