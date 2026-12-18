/* ============================================================================
   Project: Global Stock Exchanges (S&P Global DUNL reference data)
   Script:  02_market_tax_analysis.sql
   Purpose: Analyze equity closing conventions, dividend withholding tax drag,
            and multi-market currency coverage across global exchanges.
   ============================================================================ */

-- Query 1: Summarize equity closing price methodologies across exchanges to see
-- which benchmark conventions (e.g., Auction close, VWAP, Last traded) dominate.
SELECT
    closePriceUsed AS close_methodology,
    COUNT(*) AS exchange_count,
    CAST(ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1) AS DECIMAL(5,1)) AS pct_of_exchanges
FROM dbo.global_equity_close_price
GROUP BY closePriceUsed
ORDER BY exchange_count DESC;

-- Query 2: Summarize dividend withholding tax rates across jurisdictions,
-- converting decimal float values to rounded percentages to remove binary precision noise.
SELECT
    CAST(ROUND(withholdingTax * 100, 2) AS DECIMAL(5,2)) AS tax_rate_pct,
    COUNT(*) AS jurisdiction_count,
    STRING_AGG(countryRegionOfDomicile, ', ') WITHIN GROUP (ORDER BY countryRegionOfDomicile) AS sample_jurisdictions
FROM dbo.withholding_tax_rates
GROUP BY CAST(ROUND(withholdingTax * 100, 2) AS DECIMAL(5,2))
ORDER BY tax_rate_pct DESC;

-- Query 3: Profile all 114 equity exchanges alongside their currency codes and
-- dividend withholding tax ranges without row fan-out.
-- CTEs normalize known country-label discrepancies (e.g., Viet Nam, Bosnia,
-- Côte d'Ivoire, Trinidad & Tobago) and pre-aggregate one-to-many reference
-- tables to the country grain before joining.
WITH CountryCurrencies AS (
    SELECT
        e.countryRegion,
        STRING_AGG(c.currencyCode, ', ') WITHIN GROUP (ORDER BY c.currencyCode) AS currency_codes
    FROM (SELECT DISTINCT countryRegion FROM dbo.global_equity_close_price) AS e
    LEFT JOIN dbo.currency AS c
        ON ';' + c.countryRegion + ';' LIKE '%;' +
           CASE e.countryRegion
               WHEN 'Vietnam' THEN 'Viet Nam'
               ELSE e.countryRegion
           END + ';%'
    GROUP BY e.countryRegion
),
CountryTaxes AS (
    SELECT
        CASE countryRegionOfDomicile
            WHEN 'Bosnia'            THEN 'Bosnia and Herzegovina'
            WHEN 'Côte d''Ivoire'    THEN 'Cote d''Ivoire'
            WHEN 'Trinidad & Tobago' THEN 'Trinidad and Tobago'
            ELSE countryRegionOfDomicile
        END AS countryRegion,
        COUNT(*) AS tax_regime_count,
        CAST(ROUND(MIN(withholdingTax) * 100, 2) AS DECIMAL(5,2)) AS min_tax_pct,
        CAST(ROUND(MAX(withholdingTax) * 100, 2) AS DECIMAL(5,2)) AS max_tax_pct
    FROM dbo.withholding_tax_rates
    GROUP BY
        CASE countryRegionOfDomicile
            WHEN 'Bosnia'            THEN 'Bosnia and Herzegovina'
            WHEN 'Côte d''Ivoire'    THEN 'Cote d''Ivoire'
            WHEN 'Trinidad & Tobago' THEN 'Trinidad and Tobago'
            ELSE countryRegionOfDomicile
        END
)
SELECT
    e.countryRegion AS market,
    e.stockExchange AS stock_exchange,
    e.MIC AS mic,
    e.closePriceUsed AS close_methodology,
    e.localCloseTime AS local_close_time,
    cc.currency_codes,
    ct.tax_regime_count,
    ct.min_tax_pct,
    ct.max_tax_pct
FROM dbo.global_equity_close_price AS e
LEFT JOIN CountryCurrencies AS cc
    ON e.countryRegion = cc.countryRegion
LEFT JOIN CountryTaxes AS ct
    ON e.countryRegion = ct.countryRegion
ORDER BY e.countryRegion, e.stockExchange;

-- Query 4: Exception audit listing markets with true source coverage gaps
-- after resolving cross-table country naming differences.
WITH CountryCurrencies AS (
    SELECT
        e.countryRegion,
        STRING_AGG(c.currencyCode, ', ') WITHIN GROUP (ORDER BY c.currencyCode) AS currency_codes
    FROM (SELECT DISTINCT countryRegion FROM dbo.global_equity_close_price) AS e
    LEFT JOIN dbo.currency AS c
        ON ';' + c.countryRegion + ';' LIKE '%;' +
           CASE e.countryRegion
               WHEN 'Vietnam' THEN 'Viet Nam'
               ELSE e.countryRegion
           END + ';%'
    GROUP BY e.countryRegion
),
CountryTaxes AS (
    SELECT
        CASE countryRegionOfDomicile
            WHEN 'Bosnia'            THEN 'Bosnia and Herzegovina'
            WHEN 'Côte d''Ivoire'    THEN 'Cote d''Ivoire'
            WHEN 'Trinidad & Tobago' THEN 'Trinidad and Tobago'
            ELSE countryRegionOfDomicile
        END AS countryRegion,
        CAST(ROUND(MAX(withholdingTax) * 100, 2) AS DECIMAL(5,2)) AS max_tax_pct
    FROM dbo.withholding_tax_rates
    GROUP BY
        CASE countryRegionOfDomicile
            WHEN 'Bosnia'            THEN 'Bosnia and Herzegovina'
            WHEN 'Côte d''Ivoire'    THEN 'Cote d''Ivoire'
            WHEN 'Trinidad & Tobago' THEN 'Trinidad and Tobago'
            ELSE countryRegionOfDomicile
        END
)
SELECT
    e.countryRegion AS unmatched_market,
    e.stockExchange AS stock_exchange,
    e.MIC AS mic,
    cc.currency_codes,
    ct.max_tax_pct
FROM dbo.global_equity_close_price AS e
LEFT JOIN CountryCurrencies AS cc
    ON e.countryRegion = cc.countryRegion
LEFT JOIN CountryTaxes AS ct
    ON e.countryRegion = ct.countryRegion
WHERE cc.currency_codes IS NULL
   OR ct.max_tax_pct IS NULL
ORDER BY e.countryRegion;
