-- Executive Revenue & Time-Series Growth (YoY, MoM, QoQ, Velocity, Day-Type, Discounts)

/* ============================================================================
   MODULE 1: EXECUTIVE REVENUE & TIME-SERIES GROWTH
============================================================================ */

USE sls;
GO

-- 1.1 Year-over-Year (YoY) Revenue Growth
WITH YoY_Analysis AS (
    SELECT 
        dd.CalendarYear AS SalesYear,
        SUM(fs.LineTotal) AS CurrentYearSales,
        LAG(SUM(fs.LineTotal)) OVER (ORDER BY dd.CalendarYear) AS PreviousYearSales
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Date AS dd
        ON fs.DateKey = dd.DateKey
    WHERE fs.DateKey <> -1
      AND dd.CalendarYear >= 2024
    GROUP BY dd.CalendarYear
)
SELECT 
    SalesYear,
    CAST(CurrentYearSales AS DECIMAL(18, 2)) AS CurrentYearSales,
    CAST(COALESCE(PreviousYearSales, 0) AS DECIMAL(18, 2)) AS PreviousYearSales,
    CAST(COALESCE(CurrentYearSales - PreviousYearSales, 0) AS DECIMAL(18, 2)) AS YoY_Growth,
    CAST(
        COALESCE(((CurrentYearSales - PreviousYearSales) / NULLIF(PreviousYearSales, 0)) * 100, 0) 
        AS DECIMAL(10, 1)
    ) AS YoY_GrowthPct,
    CASE
        WHEN PreviousYearSales IS NULL THEN 'Baseline'
        WHEN CurrentYearSales >= PreviousYearSales THEN 'Increase'
        ELSE 'Decrease'
    END AS GrowthCategory
FROM YoY_Analysis
ORDER BY SalesYear ASC;
GO

-- 1.2 Month-over-Month (MoM) Revenue Growth
WITH MoM_Analysis AS (
    SELECT 
        dd.CalendarYear AS SalesYear,
        dd.CalendarMonth AS MonthNumber,
        DATETRUNC(MONTH, dd.FullDate) AS MonthStartDate,
        SUM(fs.LineTotal) AS CurrentMonthSales,
        LAG(SUM(fs.LineTotal)) OVER (ORDER BY dd.CalendarYear, dd.CalendarMonth) AS PreviousMonthSales
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Date AS dd
        ON fs.DateKey = dd.DateKey
    WHERE fs.DateKey <> -1
      AND dd.CalendarYear >= 2024
    GROUP BY 
        dd.CalendarYear,
        dd.CalendarMonth,
        DATETRUNC(MONTH, dd.FullDate)
)
SELECT 
    SalesYear,
    MonthNumber,
    MonthStartDate,
    CAST(CurrentMonthSales AS DECIMAL(18, 2)) AS CurrentMonthSales,
    CAST(COALESCE(PreviousMonthSales, 0) AS DECIMAL(18, 2)) AS PreviousMonthSales,
    CAST(COALESCE(CurrentMonthSales - PreviousMonthSales, 0) AS DECIMAL(18, 2)) AS MoM_Growth,
    CAST(
        COALESCE(((CurrentMonthSales - PreviousMonthSales) / NULLIF(PreviousMonthSales, 0)) * 100, 0) 
        AS DECIMAL(10, 1)
    ) AS MoM_GrowthPct,
    CASE
        WHEN PreviousMonthSales IS NULL THEN 'Baseline'
        WHEN CurrentMonthSales >= PreviousMonthSales THEN 'Increase'
        ELSE 'Decrease'
    END AS GrowthCategory
FROM MoM_Analysis
ORDER BY SalesYear ASC, MonthNumber ASC;
GO

-- 1.3 Quarter-over-Quarter (QoQ) Revenue Growth
WITH QoQ_Analysis AS (
    SELECT 
        dd.CalendarYear AS SalesYear,
        dd.CalendarQuarter,
        SUM(fs.LineTotal) AS CurrentQuarterSales,
        LAG(SUM(fs.LineTotal)) OVER (ORDER BY dd.CalendarYear, dd.CalendarQuarter) AS PreviousQuarterSales
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Date AS dd
        ON fs.DateKey = dd.DateKey
    WHERE fs.DateKey <> -1
      AND dd.CalendarYear >= 2024
    GROUP BY 
        dd.CalendarYear,
        dd.CalendarQuarter
)
SELECT 
    CONCAT(SalesYear, '-Q', CalendarQuarter) AS QuarterLabel,
    CAST(CurrentQuarterSales AS DECIMAL(18, 2)) AS CurrentQuarterSales,
    CAST(COALESCE(PreviousQuarterSales, 0) AS DECIMAL(18, 2)) AS PreviousQuarterSales,
    CAST(COALESCE(CurrentQuarterSales - PreviousQuarterSales, 0) AS DECIMAL(18, 2)) AS QoQ_Growth,
    CAST(
        COALESCE(((CurrentQuarterSales - PreviousQuarterSales) / NULLIF(PreviousQuarterSales, 0)) * 100, 0) 
        AS DECIMAL(10, 1)
    ) AS QoQ_GrowthPct,
    CASE
        WHEN PreviousQuarterSales IS NULL THEN 'Baseline'
        WHEN CurrentQuarterSales >= PreviousQuarterSales THEN 'Increase'
        ELSE 'Decrease'
    END AS GrowthCategory
FROM QoQ_Analysis
ORDER BY SalesYear ASC, CalendarQuarter ASC;
GO

-- 1.4 Daily Sales & Order Velocity
WITH DailyMetrics AS (
    SELECT 
        dd.DateKey,
        COUNT(DISTINCT fs.OrderID) AS DailyOrders,
        SUM(fs.LineTotal) AS DailySales
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Date AS dd
        ON fs.DateKey = dd.DateKey
    WHERE fs.DateKey <> -1
      AND dd.CalendarYear >= 2024
    GROUP BY dd.DateKey
)
SELECT 
    COUNT(DateKey) AS ActiveSellingDays,
    CAST(AVG(DailyOrders * 1.0) AS DECIMAL(10, 1)) AS AvgDailyOrders,
    CAST(AVG(DailySales) AS DECIMAL(18, 2)) AS AvgDailySales
FROM DailyMetrics;
GO

-- 1.5 Weekend vs. Workday Performance
SELECT 
    CASE WHEN dd.IsWeekend = 1 THEN 'Weekend' ELSE 'Workday' END AS DayType,
    COUNT(DISTINCT fs.OrderID) AS TotalOrders,
    CAST(SUM(fs.LineTotal) AS DECIMAL(18, 2)) AS TotalSales,
    CAST((SUM(fs.LineTotal) / NULLIF(SUM(SUM(fs.LineTotal)) OVER(), 0)) * 100 AS DECIMAL(10, 1)) AS RevenueSharePct,
    CAST(SUM(fs.LineTotal) / NULLIF(COUNT(DISTINCT fs.OrderID), 0) AS DECIMAL(18, 2)) AS AvgOrderValue
FROM gold.Fact_Sales AS fs
INNER JOIN gold.Dim_Date AS dd
    ON fs.DateKey = dd.DateKey
WHERE fs.DateKey <> -1
  AND dd.CalendarYear >= 2024
GROUP BY CASE WHEN dd.IsWeekend = 1 THEN 'Weekend' ELSE 'Workday' END
ORDER BY TotalSales DESC;
GO

-- 1.6 Average Order Value & Basket Size by Region and Channel
SELECT 
    dc.Region,
    dof.Channel,
    COUNT(DISTINCT fs.OrderID) AS TotalOrders,
    CAST(SUM(fs.LineTotal) / NULLIF(COUNT(DISTINCT fs.OrderID), 0) AS DECIMAL(18, 2)) AS AvgSalesPerOrder,
    CAST((SUM(fs.Quantity) * 1.0) / NULLIF(COUNT(DISTINCT fs.OrderID), 0) AS DECIMAL(10, 1)) AS AvgItemsPerOrder
FROM gold.Fact_Sales AS fs
INNER JOIN gold.Dim_Customers AS dc
    ON fs.CustomerKey = dc.CustomerKey
INNER JOIN gold.Dim_Order_Flags AS dof
    ON fs.OrderFlagKey = dof.OrderFlagKey
WHERE fs.DateKey <> -1
  AND fs.CustomerKey <> -1
  AND fs.OrderFlagKey <> -1
GROUP BY 
    dc.Region,
    dof.Channel
ORDER BY AvgSalesPerOrder DESC;
GO

-- 1.7 Order Discount Tier & Margin Impact Analysis
WITH OrderLevelSummary AS (
    SELECT 
        OrderID,
        SUM(Quantity) AS TotalItems,
        SUM(GrossRevenue) AS TotalGrossRevenue,
        SUM(NetRevenue) AS TotalNetRevenue,
        SUM(DiscountAmount) AS TotalDiscountAmount,
        SUM(TaxAmount) AS TotalTax,
        SUM(DiscountAmount) / NULLIF(SUM(GrossRevenue), 0) AS DiscountRatio
    FROM gold.Fact_Sales
    WHERE DateKey <> -1
    GROUP BY OrderID
),
DiscountTiers AS (
    SELECT 
        OrderID,
        TotalItems,
        TotalGrossRevenue,
        TotalNetRevenue,
        TotalTax,
        TotalDiscountAmount,
        CASE
            WHEN TotalDiscountAmount = 0 THEN '1. No Discount (0%)'
            WHEN DiscountRatio < 0.10 THEN '2. Low Discount (<10%)'
            WHEN DiscountRatio BETWEEN 0.10 AND 0.20 THEN '3. Medium Discount (10-20%)'
            ELSE '4. High Discount (>20%)'
        END AS DiscountTier
    FROM OrderLevelSummary
)
SELECT 
    DiscountTier,
    COUNT(OrderID) AS TotalOrders,
    CAST((SUM(TotalDiscountAmount) / NULLIF(SUM(TotalGrossRevenue), 0)) * 100 AS DECIMAL(10, 1)) AS DiscountPenetrationPct,
    CAST((SUM(TotalTax) / NULLIF(SUM(TotalNetRevenue), 0)) * 100 AS DECIMAL(10, 1)) AS EffectiveTaxPct,
    CAST(AVG(TotalItems * 1.0) AS DECIMAL(10, 2)) AS AvgUnitsPerOrder,
    CAST(AVG(TotalGrossRevenue) AS DECIMAL(18, 2)) AS AvgGrossRevenuePerOrder,
    CAST(AVG(TotalNetRevenue) AS DECIMAL(18, 2)) AS AvgNetRevenuePerOrder,
    CAST(SUM(TotalNetRevenue) AS DECIMAL(18, 2)) AS TotalNetRevenue
FROM DiscountTiers
GROUP BY DiscountTier
ORDER BY DiscountTier ASC;
GO