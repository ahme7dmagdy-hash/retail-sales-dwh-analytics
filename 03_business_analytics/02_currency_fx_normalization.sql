/* ============================================================================
   MODULE 2: MULTI-CURRENCY & FX NORMALIZATION
============================================================================ */

USE sls;
GO

-- 2.1 Total Revenue Exposure by Currency
SELECT 
    er.Currency,
    CAST(SUM(fs.NetRevenue) AS DECIMAL(18, 2)) AS TotalUSDRevenue
FROM gold.Fact_Sales AS fs
INNER JOIN gold.Fact_ExchangeRates AS er
    ON fs.OrderDate = er.Date
WHERE fs.DateKey <> -1
GROUP BY er.Currency
ORDER BY TotalUSDRevenue DESC;
GO

-- 2.2 Constant Currency vs. Historical Local FX Impact
WITH ConstantRates AS (
    SELECT 
        Currency,
        AVG(RateToDate) AS ConstantRate
    FROM gold.Fact_ExchangeRates
    WHERE Date >= '2025-01-01'
      AND Date < '2026-01-01'
    GROUP BY Currency
),
ConstantCurrencyAnalysis AS (
    SELECT 
        fx.Currency,
        YEAR(fs.OrderDate) AS SalesYear,
        MONTH(fs.OrderDate) AS SalesMonth,
        SUM(fs.NetRevenue) AS USD_Revenue,
        SUM(fs.NetRevenue * fx.RateToDate) AS HistoricalLocalRevenue,
        SUM(fs.NetRevenue * cr.ConstantRate) AS ConstantCurrencyRevenue
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Fact_ExchangeRates AS fx
        ON fs.OrderDate = fx.Date
    INNER JOIN ConstantRates AS cr
        ON fx.Currency = cr.Currency
    WHERE fs.DateKey <> -1
      AND fs.OrderDate >= '2025-01-01'
    GROUP BY 
        fx.Currency,
        YEAR(fs.OrderDate),
        MONTH(fs.OrderDate)
)
SELECT 
    Currency,
    SalesYear,
    SalesMonth,
    CAST(USD_Revenue AS DECIMAL(18, 2)) AS USD_Revenue,
    CAST(HistoricalLocalRevenue AS DECIMAL(18, 2)) AS HistoricalLocalRevenue,
    CAST(ConstantCurrencyRevenue AS DECIMAL(18, 2)) AS ConstantCurrencyRevenue,
    CAST(HistoricalLocalRevenue - ConstantCurrencyRevenue AS DECIMAL(18, 2)) AS FX_ImpactLocal,
    CAST(
        ((HistoricalLocalRevenue - ConstantCurrencyRevenue) / NULLIF(ConstantCurrencyRevenue, 0)) * 100 
        AS DECIMAL(10, 2)
    ) AS FX_ImpactPct
FROM ConstantCurrencyAnalysis
ORDER BY 
    Currency ASC,
    SalesYear ASC,
    SalesMonth ASC;
GO

