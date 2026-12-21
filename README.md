# Global Stock Exchanges & Dividend Withholding Tax Analysis (S&P Global)

An exploratory data audit and cross-table reference analysis of global equity exchanges, ISO currency mappings, and dividend withholding tax rates using S&P Global reference datasets from their Data Unlocked (DUNL) portal in **Microsoft SQL Server**.

You can view the corresponding Tableau dashboard at: https://public.tableau.com/shared/5QTZG8Q3H?:display_count=n&:origin=viz_share_link

Instead of assuming clean 1-to-1 joins, this project focuses on validating table grain, resolving cross-table string mismatches, and preventing row fan-out across one-to-many financial reference tables.

---

## Repository Structure

* **`01_data_exploration.sql`** — Schema audit, row-count verification, primary key (`ID`) uniqueness checks, `NULL` root-cause investigation, and raw value formatting previews.
* **`02_market_tax_analysis.sql`** — Closing price convention breakdown, withholding tax distribution, CTE-based cross-table join at the 114-exchange grain, and a final exception audit of unmatched markets.

---

## Data Source & Setup

1. The raw files (`global_equity_close_price.csv`, `currency.csv`, and `withholding_tax_rates.csv`) are omitted from the repository.
2. They were loaded into SQL Server (`GlobalStockExchanges`) from the S&P Global Data Unlocked portal.
3. The datasets were obtained on December 5, 2026. S&P Global may have updated the datasets in Data Unlocked since then.

---

## Dataset Overview

Database: `GlobalStockExchanges`

| Table | Rows | Grain / Description |
| :--- | :---: | :--- |
| `dbo.global_equity_close_price` | 114 | One row per global stock exchange (MIC, closing price methodology, local close time) |
| `dbo.currency` | 208 | ISO 4217 currency codes (active, historical/retired, and supranational units) |
| `dbo.withholding_tax_rates` | 112 | Statutory dividend withholding tax rates by domicile and tax rate type |

---

## Key Data Quality Findings & How They Were Solved

1. **Valid Domain `NULL`s vs. Dirty Data (`01_data_exploration.sql`)**
   * 13 rows in `dbo.currency` have `NULL` in `countryRegion`. Inspection confirmed these are valid supranational units and precious-metal benchmarks (`XAD`, `XAG`, `XAU`, `XBA`–`XBD`, `XDR`) rather than missing country records.
2. **Floating-Point Noise & Multi-Tier Tax Regimes (`02_market_tax_analysis.sql`)**
   * `withholdingTax` is stored as a decimal `float` with binary precision artifacts (e.g., `0.0700000002980232` for Argentina's 7% rate), cleaned via `CAST(ROUND(withholdingTax * 100, 2) AS DECIMAL(5,2))`.
   * Jurisdictions like **Brazil** (`17.50%` and `10.00%`) and **China** (`10.00%` and `0.00%`) appear multiple times under distinct `taxRateType` regimes.
3. **Preventing Join Fan-Out (`225 Rows` → `114 Rows`)**
   * `dbo.currency` stores shared currencies as semicolon-delimited strings (e.g., `Sint Maarten;Curacao;...`) alongside historical/retired ISO codes (e.g., `ARA` alongside `ARS` for Argentina; `ATS` alongside `EUR` for Austria).
   * A direct `LEFT JOIN` inflated the 114 exchanges to **225 rows**. Pre-aggregating `currency` (using semicolon boundary matching `';' + countryRegion + ';'`) and `withholding_tax_rates` inside `WITH` CTEs locked the output back to the exact **114-exchange** grain.
4. **Exception Audit & Country-Key Standardization (`22` → `17` Unmatched Rows)**
   * Auditing `LEFT JOIN` nulls uncovered cross-table naming discrepancies (`Vietnam` vs. `Viet Nam`, `Bosnia and Herzegovina` vs. `Bosnia`, `Trinidad and Tobago` vs. `Trinidad & Tobago`). Normalizing those keys in `CASE` statements recovered 5 exchange rows, leaving **17 exchanges** with genuine source coverage gaps (such as `United States` and `United Kingdom` absent from the withholding tax table, and `China`, `Hong Kong`, and `Taiwan` absent from the currency table).

---

## Analytical Highlights

* **Closing Price Conventions:** Pure `Auction close` is the single most common methodology across global exchanges (**50 exchanges / 43.9%**), followed by `Last traded price` (**19 / 16.7%**), `Auction Close/Last Traded Price` (**15 / 13.2%**), and `VWAP` (**14 / 12.3%**).
* **Dividend Withholding Tax Spread:** Rates span from **0.00%** (22 entries, including Bahrain, Cyprus, Estonia, and Hong Kong) up to **35.00%** (Chile, Czech Republic, Slovakia, and Switzerland), with common mid-range clusters at **10.00%** (19 entries) and **15.00%** (17 entries).

---

## SQL Techniques Demonstrated

* **Data Profiling & QA:** `COUNT(*)`, `COUNT(DISTINCT ...)`, `INFORMATION_SCHEMA` / schema inspection, `IS NULL` exception filtering
* **String & Type Normalization:** `CAST`, `ROUND`, `CASE` key mapping, delimiter-safe `LIKE` pattern matching (`';' + col + ';'`)
* **Aggregation & Grain Control:** `GROUP BY`, `STRING_AGG(...) WITHIN GROUP (ORDER BY ...)`, `MIN`/`MAX` range summaries, multi-CTE pre-aggregation (`WITH`)
