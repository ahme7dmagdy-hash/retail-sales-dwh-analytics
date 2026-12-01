/* ============================================================================
   MODULE 3: CUSTOMER INTELLIGENCE & SEGMENTATION
============================================================================ */

USE sls;
GO

-- 3.1 RFM (Recency, Frequency, Monetary) Customer Segmentation
WITH DateSnapshot AS (
    SELECT MAX(OrderDate) AS MaxOrderDate
    FROM gold.Fact_Sales
    WHERE DateKey <> -1
      AND OrderDate <= CAST(GETDATE() AS DATE)
),
CustomerMetrics AS (
    SELECT 
        fs.CustomerKey,
        DATEDIFF(DAY, MAX(fs.OrderDate), ds.MaxOrderDate) AS RecencyDays,
        COUNT(DISTINCT fs.OrderKey) AS FrequencyOrders,
        SUM(fs.NetRevenue) AS MonetaryRevenue
    FROM gold.Fact_Sales AS fs
    CROSS JOIN DateSnapshot AS ds
    WHERE fs.CustomerKey <> -1
      AND fs.DateKey <> -1
      AND fs.OrderDate <= CAST(GETDATE() AS DATE)
    GROUP BY 
        fs.CustomerKey,
        ds.MaxOrderDate
),
RFMScores AS (
    SELECT 
        CustomerKey,
        RecencyDays,
        FrequencyOrders,
        MonetaryRevenue,
        NTILE(5) OVER (ORDER BY RecencyDays DESC) AS R_Score,
        NTILE(5) OVER (ORDER BY FrequencyOrders ASC) AS F_Score,
        NTILE(5) OVER (ORDER BY MonetaryRevenue ASC) AS M_Score
    FROM CustomerMetrics
),
CustomerSegmented AS (
    SELECT 
        CustomerKey,
        RecencyDays,
        FrequencyOrders,
        MonetaryRevenue,
        CONCAT(R_Score, F_Score, M_Score) AS RFM_Cell,
        CASE 
            WHEN R_Score >= 4 AND F_Score >= 4 AND M_Score >= 4 THEN 'Champions'
            WHEN R_Score >= 3 AND F_Score >= 3 THEN 'Loyal Customers'
            WHEN R_Score >= 4 AND F_Score <= 2 THEN 'Potential Loyalists'
            WHEN R_Score <= 2 AND F_Score >= 3 THEN 'At Risk'
            WHEN R_Score <= 2 AND F_Score <= 2 THEN 'Hibernating / Lost'
            ELSE 'Needs Attention'
        END AS CustomerSegment
    FROM RFMScores
)
SELECT 
    CustomerSegment,
    COUNT(CustomerKey) AS CustomerCount,
    CAST((COUNT(CustomerKey) * 1.0 / NULLIF(SUM(COUNT(CustomerKey)) OVER(), 0)) * 100 AS DECIMAL(10, 2)) AS CustomerSharePct,
    CAST(AVG(RecencyDays * 1.0) AS DECIMAL(10, 0)) AS AvgRecencyDays,
    CAST(AVG(FrequencyOrders * 1.0) AS DECIMAL(10, 1)) AS AvgOrderFrequency,
    CAST(AVG(MonetaryRevenue) AS DECIMAL(18, 2)) AS AvgMonetaryRevenue,
    CAST(SUM(MonetaryRevenue) AS DECIMAL(18, 2)) AS TotalMonetaryRevenue
FROM CustomerSegmented
GROUP BY CustomerSegment
ORDER BY SUM(MonetaryRevenue) DESC;
GO

-- 3.2 Geographic Performance Tier 1: Top 10 Regions
SELECT TOP 10
    dc.Region,
    CAST(SUM(fs.NetRevenue) AS DECIMAL(18, 2)) AS TotalRevenue,
    COUNT(DISTINCT fs.CustomerKey) AS TotalCustomers,
    CAST(SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.CustomerKey), 0) AS DECIMAL(18, 2)) AS AvgCustomerSpend,
    DENSE_RANK() OVER (ORDER BY SUM(fs.NetRevenue) DESC) AS RevenueRank,
    DENSE_RANK() OVER (ORDER BY COUNT(DISTINCT fs.CustomerKey) DESC) AS CustomerCountRank,
    DENSE_RANK() OVER (ORDER BY SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.CustomerKey), 0) DESC) AS AvgSpendRank
FROM gold.Fact_Sales AS fs
INNER JOIN gold.Dim_Customers AS dc
    ON fs.CustomerKey = dc.CustomerKey
WHERE fs.CustomerKey <> -1
  AND fs.DateKey <> -1
GROUP BY dc.Region
ORDER BY SUM(fs.NetRevenue) DESC;
GO

-- 3.3 Geographic Performance Tier 2: Top 10 Cities
SELECT TOP 10
    dc.City,
    CAST(SUM(fs.NetRevenue) AS DECIMAL(18, 2)) AS TotalRevenue,
    COUNT(DISTINCT fs.CustomerKey) AS TotalCustomers,
    CAST(SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.CustomerKey), 0) AS DECIMAL(18, 2)) AS AvgCustomerSpend,
    DENSE_RANK() OVER (ORDER BY SUM(fs.NetRevenue) DESC) AS RevenueRank,
    DENSE_RANK() OVER (ORDER BY COUNT(DISTINCT fs.CustomerKey) DESC) AS CustomerCountRank,
    DENSE_RANK() OVER (ORDER BY SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.CustomerKey), 0) DESC) AS AvgSpendRank
FROM gold.Fact_Sales AS fs
INNER JOIN gold.Dim_Customers AS dc
    ON fs.CustomerKey = dc.CustomerKey
WHERE fs.CustomerKey <> -1
  AND fs.DateKey <> -1
GROUP BY dc.City
ORDER BY SUM(fs.NetRevenue) DESC;
GO

-- 3.4 Geographic Performance Tier 3: Top 10 ZipCodes
SELECT TOP 10
    dc.Region,
    dc.City,
    dc.ZipCode,
    CAST(SUM(fs.NetRevenue) AS DECIMAL(18, 2)) AS TotalRevenue,
    COUNT(DISTINCT fs.CustomerKey) AS TotalCustomers,
    CAST(SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.CustomerKey), 0) AS DECIMAL(18, 2)) AS AvgCustomerSpend,
    DENSE_RANK() OVER (ORDER BY SUM(fs.NetRevenue) DESC) AS RevenueRank,
    DENSE_RANK() OVER (ORDER BY COUNT(DISTINCT fs.CustomerKey) DESC) AS CustomerCountRank,
    DENSE_RANK() OVER (ORDER BY SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.CustomerKey), 0) DESC) AS AvgSpendRank
FROM gold.Fact_Sales AS fs
INNER JOIN gold.Dim_Customers AS dc
    ON fs.CustomerKey = dc.CustomerKey
WHERE fs.CustomerKey <> -1
  AND fs.DateKey <> -1
GROUP BY 
    dc.Region,
    dc.City,
    dc.ZipCode
ORDER BY SUM(fs.NetRevenue) DESC;
GO

-- 3.5 Demographic Age Bracket Spend Analysis
WITH CustomerAgeBase AS (
    SELECT 
        dc.CustomerKey,
        DATEDIFF(YEAR, dc.BirthDate, MAX(fs.OrderDate)) AS CustomerAge
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Customers AS dc
        ON fs.CustomerKey = dc.CustomerKey
    WHERE fs.DateKey <> -1
      AND fs.CustomerKey <> -1
      AND dc.BirthDate IS NOT NULL
      AND dc.BirthDate <> '1900-01-01'
    GROUP BY 
        dc.CustomerKey,
        dc.BirthDate
),
AgeSegmentation AS (
    SELECT 
        CustomerKey,
        CASE
            WHEN CustomerAge BETWEEN 18 AND 24 THEN '1. 18-24'
            WHEN CustomerAge BETWEEN 25 AND 34 THEN '2. 25-34'
            WHEN CustomerAge BETWEEN 35 AND 44 THEN '3. 35-44'
            WHEN CustomerAge BETWEEN 45 AND 54 THEN '4. 45-54'
            WHEN CustomerAge BETWEEN 55 AND 64 THEN '5. 55-64'
            ELSE '6. 65+'
        END AS AgeBracket
    FROM CustomerAgeBase
)
SELECT 
    ag.AgeBracket,
    COUNT(DISTINCT ag.CustomerKey) AS TotalCustomers,
    COUNT(DISTINCT fs.OrderKey) AS TotalOrders,
    SUM(fs.Quantity) AS TotalItems,
    CAST(SUM(fs.NetRevenue) AS DECIMAL(18, 2)) AS TotalRevenue,
    CAST(SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT ag.CustomerKey), 0) AS DECIMAL(18, 2)) AS AvgBracketSpend,
    CAST((SUM(fs.NetRevenue) / NULLIF(SUM(SUM(fs.NetRevenue)) OVER(), 0)) * 100 AS DECIMAL(10, 1)) AS RevenueSharePct
FROM gold.Fact_Sales AS fs
INNER JOIN AgeSegmentation AS ag
    ON fs.CustomerKey = ag.CustomerKey
WHERE fs.DateKey <> -1
GROUP BY ag.AgeBracket
ORDER BY ag.AgeBracket ASC;
GO

-- 3.6 Monthly Customer Cohort Retention Analysis
WITH CustomerFirstPurchase AS (
    SELECT 
        fs.CustomerKey,
        MIN(dd.FullDate) AS FirstOrderDate
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Date AS dd
        ON fs.DateKey = dd.DateKey
    WHERE fs.DateKey <> -1
      AND fs.CustomerKey <> -1
    GROUP BY fs.CustomerKey
),
CohortBase AS (
    SELECT 
        cfp.CustomerKey,
        dd.CalendarYear AS CohortYear,
        dd.CalendarMonth AS CohortMonth,
        DATETRUNC(MONTH, dd.FullDate) AS CohortDate
    FROM CustomerFirstPurchase AS cfp
    INNER JOIN gold.Dim_Date AS dd
        ON cfp.FirstOrderDate = dd.FullDate
),
CohortActivity AS (
    SELECT DISTINCT
        cb.CohortYear,
        cb.CohortMonth,
        cb.CustomerKey,
        DATEDIFF(MONTH, cb.CohortDate, DATETRUNC(MONTH, dd.FullDate)) AS MonthIndex
    FROM CohortBase AS cb
    INNER JOIN gold.Fact_Sales AS fs
        ON cb.CustomerKey = fs.CustomerKey
    INNER JOIN gold.Dim_Date AS dd
        ON fs.DateKey = dd.DateKey
    WHERE fs.DateKey <> -1
),
CohortSizes AS (
    SELECT 
        CohortYear,
        CohortMonth,
        COUNT(DISTINCT CustomerKey) AS InitialCohortSize
    FROM CohortBase
    GROUP BY 
        CohortYear,
        CohortMonth
)
SELECT 
    ca.CohortYear,
    ca.CohortMonth,
    cs.InitialCohortSize,
    ca.MonthIndex,
    COUNT(DISTINCT ca.CustomerKey) AS RetainedCustomers,
    CAST(
        (COUNT(DISTINCT ca.CustomerKey) * 1.0 / NULLIF(cs.InitialCohortSize, 0)) * 100 
        AS DECIMAL(10, 1)
    ) AS RetentionRatePct
FROM CohortActivity AS ca
INNER JOIN CohortSizes AS cs
    ON ca.CohortYear = cs.CohortYear
   AND ca.CohortMonth = cs.CohortMonth
GROUP BY 
    ca.CohortYear,
    ca.CohortMonth,
    cs.InitialCohortSize,
    ca.MonthIndex
ORDER BY 
    ca.CohortYear ASC,
    ca.CohortMonth ASC,
    ca.MonthIndex ASC;
GO

-- 3.7 Anonymous / Unidentified Guest Checkout Revenue Share
WITH OverallSales AS (
    SELECT SUM(NetRevenue) AS TotalOverallRevenue
    FROM gold.Fact_Sales
    WHERE DateKey <> -1
),
AnonymousBreakdown AS (
    SELECT 
        dc.Region,
        dc.City,
        COUNT(DISTINCT fs.OrderID) AS TotalAnonymousOrders,
        SUM(fs.NetRevenue) AS TotalAnonymousRevenue
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Customers AS dc
        ON fs.CustomerKey = dc.CustomerKey
    WHERE fs.CustomerKey = -1
      AND fs.DateKey <> -1
    GROUP BY 
        dc.Region,
        dc.City
)
SELECT 
    ab.Region,
    ab.City,
    ab.TotalAnonymousOrders,
    CAST(ab.TotalAnonymousRevenue AS DECIMAL(18, 2)) AS TotalAnonymousRevenue,
    CAST((ab.TotalAnonymousRevenue / NULLIF(os.TotalOverallRevenue, 0)) * 100 AS DECIMAL(10, 2)) AS ShareOfCompanyRevenuePct,
    CAST(os.TotalOverallRevenue AS DECIMAL(18, 2)) AS TotalCompanyRevenue
FROM AnonymousBreakdown AS ab
CROSS JOIN OverallSales AS os
ORDER BY ab.TotalAnonymousRevenue DESC;
GO
