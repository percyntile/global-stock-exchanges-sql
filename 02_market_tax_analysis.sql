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
