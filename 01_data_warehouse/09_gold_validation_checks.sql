/* ============================================================================
   SCRIPT:  09_gold_validation_checks.sql
   PURPOSE: Post-load reconciliation, row-count audit, unknown (-1) surrogate
            key distribution, and date-anomaly verification on Gold tables
============================================================================ */

USE sls;
GO

-- 1. Row-Count Reconciliation Across All Gold Tables
SELECT 'gold.Dim_Customers'     AS TableName, COUNT(*) AS TotalRows FROM gold.Dim_Customers
UNION ALL
SELECT 'gold.Dim_Campaign'      AS TableName, COUNT(*) AS TotalRows FROM gold.Dim_Campaign
UNION ALL
SELECT 'gold.Dim_Products'      AS TableName, COUNT(*) AS TotalRows FROM gold.Dim_Products
UNION ALL
SELECT 'gold.Dim_Order_Flags'   AS TableName, COUNT(*) AS TotalRows FROM gold.Dim_Order_Flags
UNION ALL
SELECT 'gold.Dim_Date'          AS TableName, COUNT(*) AS TotalRows FROM gold.Dim_Date
UNION ALL
SELECT 'gold.Fact_ExchangeRates'AS TableName, COUNT(*) AS TotalRows FROM gold.Fact_ExchangeRates
UNION ALL
SELECT 'gold.Fact_Sales'        AS TableName, COUNT(*) AS TotalRows FROM gold.Fact_Sales;
GO

-- 2. Unknown (-1) Surrogate Key Mapping Audit in Fact_Sales
SELECT 
    COUNT(*) AS TotalFactLines,
    SUM(CASE WHEN CustomerKey  = -1 THEN 1 ELSE 0 END) AS UnknownCustomerLines,
    SUM(CASE WHEN ProductKey   = -1 THEN 1 ELSE 0 END) AS UnknownProductLines,
    SUM(CASE WHEN DateKey      = -1 THEN 1 ELSE 0 END) AS UnknownDateLines,
    SUM(CASE WHEN OrderFlagKey = -1 THEN 1 ELSE 0 END) AS UnknownOrderFlagLines,
    SUM(CASE WHEN CampaignKey  = -1 THEN 1 ELSE 0 END) AS NonCampaignLines
FROM gold.Fact_Sales;
GO

-- 3. Grain Uniqueness Check (Verify zero duplicate OrderID + LineItemID rows)
SELECT 
    OrderID,
    LineItemID,
    COUNT(*) AS DuplicateCount
FROM gold.Fact_Sales
GROUP BY OrderID, LineItemID
HAVING COUNT(*) > 1;
GO

-- 4. Date & Financial Sanity Audit (Null OrderDates or Negative NetRevenue)
SELECT 
    COUNT(*) AS AnomalousRows
FROM gold.Fact_Sales
WHERE OrderDate IS NULL 
   OR OrderDate = '1900-01-01'
   OR NetRevenue < 0;
GO