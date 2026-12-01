/* ============================================================================
   SCRIPT:  01_gold_bi_semantic_views.sql
   PURPOSE: BI Semantic Layer Views for Power BI DirectQuery / Import Models
============================================================================ */

USE sls;
GO

-- 1. Executive Monthly Regional Quota Attainment View (Actual vs. Target)
CREATE OR ALTER VIEW gold.vw_Regional_Target_Attainment AS
WITH MonthlyActuals AS (
    SELECT 
        dc.Region AS RegionName,
        DATETRUNC(MONTH, dd.FullDate) AS SalesMonth,
        COUNT(DISTINCT fs.OrderKey) AS ActualOrders,
        SUM(fs.Quantity) AS ActualUnits,
        SUM(fs.NetRevenue) AS ActualNetRevenue
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Customers AS dc ON fs.CustomerKey = dc.CustomerKey
    INNER JOIN gold.Dim_Date AS dd ON fs.DateKey = dd.DateKey
    WHERE fs.DateKey <> -1
      AND fs.CustomerKey <> -1
    GROUP BY dc.Region, DATETRUNC(MONTH, dd.FullDate)
)
SELECT 
    ft.RegionID,
    ft.RegionName,
    ft.TargetMonth,
    CAST(ft.TargetRevenue AS DECIMAL(18, 2)) AS TargetRevenue,
    CAST(COALESCE(ma.ActualNetRevenue, 0) AS DECIMAL(18, 2)) AS ActualNetRevenue,
    CAST(COALESCE(ma.ActualNetRevenue, 0) - ft.TargetRevenue AS DECIMAL(18, 2)) AS VarianceToTarget,
    CAST((COALESCE(ma.ActualNetRevenue, 0) / NULLIF(ft.TargetRevenue, 0)) * 100 AS DECIMAL(10, 1)) AS QuotaAttainmentPct,
    COALESCE(ma.ActualOrders, 0) AS ActualOrders,
    COALESCE(ma.ActualUnits, 0) AS ActualUnits,
    CASE 
        WHEN COALESCE(ma.ActualNetRevenue, 0) >= ft.TargetRevenue THEN 'Target Achieved'
        WHEN COALESCE(ma.ActualNetRevenue, 0) >= ft.TargetRevenue * 0.85 THEN 'Near Target (85-99%)'
        ELSE 'Below Target (<85%)'
    END AS AttainmentStatus
FROM gold.Fact_Targets AS ft
LEFT JOIN MonthlyActuals AS ma
    ON ft.RegionName = ma.RegionName
   AND ft.TargetMonth = ma.SalesMonth;
GO

-- 2. Inventory Health & Fulfillment Risk View (Stock vs. Unfulfilled Demand)
CREATE OR ALTER VIEW gold.vw_Inventory_Fulfillment_Risk AS
WITH ProductStock AS (
    SELECT 
        ProductKey,
        COUNT(DISTINCT WarehouseID) AS ActiveWarehouses,
        SUM(StockQuantity) AS TotalOnHandUnits
    FROM gold.Fact_Inventory
    WHERE ProductKey <> -1
    GROUP BY ProductKey
),
ProductDemand AS (
    SELECT 
        ProductKey,
        SUM(Quantity) AS TotalOrderedUnits,
        SUM(BilledQuantity) AS TotalBilledUnits,
        SUM(Quantity - BilledQuantity) AS UnfulfilledBacklogUnits,
        SUM((Quantity - BilledQuantity) * UnitPrice) AS UnfulfilledRevenueAtRisk
    FROM gold.Fact_Sales
    WHERE DateKey <> -1
      AND ProductKey <> -1
    GROUP BY ProductKey
)
SELECT 
    dp.ProductKey,
    dp.ProductID,
    dp.Category,
    dp.SubCategory,
    dp.ProductName,
    COALESCE(ps.ActiveWarehouses, 0) AS ActiveWarehouses,
    COALESCE(ps.TotalOnHandUnits, 0) AS TotalOnHandUnits,
    COALESCE(pd.TotalOrderedUnits, 0) AS TotalOrderedUnits,
    COALESCE(pd.TotalBilledUnits, 0) AS TotalBilledUnits,
    COALESCE(pd.UnfulfilledBacklogUnits, 0) AS UnfulfilledBacklogUnits,
    CAST(COALESCE(pd.UnfulfilledRevenueAtRisk, 0) AS DECIMAL(18, 2)) AS UnfulfilledRevenueAtRisk,
    CASE 
        WHEN COALESCE(ps.TotalOnHandUnits, 0) = 0 AND COALESCE(pd.UnfulfilledBacklogUnits, 0) > 0 
            THEN 'Critical Stockout (0 On Hand)'
        WHEN COALESCE(ps.TotalOnHandUnits, 0) < COALESCE(pd.UnfulfilledBacklogUnits, 0) 
            THEN 'Insufficient Stock to Clear Backlog'
        WHEN COALESCE(pd.UnfulfilledBacklogUnits, 0) > 0 
            THEN 'Operational Picking Delay (Stock Available)'
        ELSE 'Healthy Inventory'
    END AS InventoryDiagnosis
FROM gold.Dim_Products AS dp
LEFT JOIN ProductStock AS ps ON dp.ProductKey = ps.ProductKey
LEFT JOIN ProductDemand AS pd ON dp.ProductKey = pd.ProductKey
WHERE dp.ProductKey <> -1;
GO

-- 3. Customer RFM Segmentation View (Ready for Power BI Scatter/Bar Visuals)
CREATE OR ALTER VIEW gold.vw_Customer_RFM_Segments AS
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
    GROUP BY fs.CustomerKey, ds.MaxOrderDate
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
)
SELECT 
    r.CustomerKey,
    dc.CustomerID,
    dc.FullName,
    dc.Region,
    dc.City,
    r.RecencyDays,
    r.FrequencyOrders,
    CAST(r.MonetaryRevenue AS DECIMAL(18, 2)) AS MonetaryRevenue,
    r.R_Score,
    r.F_Score,
    r.M_Score,
    CONCAT(r.R_Score, r.F_Score, r.M_Score) AS RFM_Cell,
    CASE 
        WHEN r.R_Score >= 4 AND r.F_Score >= 4 AND r.M_Score >= 4 THEN 'Champions'
        WHEN r.R_Score >= 3 AND r.F_Score >= 3 THEN 'Loyal Customers'
        WHEN r.R_Score >= 4 AND r.F_Score <= 2 THEN 'Potential Loyalists'
        WHEN r.R_Score <= 2 AND r.F_Score >= 3 THEN 'At Risk'
        WHEN r.R_Score <= 2 AND r.F_Score <= 2 THEN 'Hibernating / Lost'
        ELSE 'Needs Attention'
    END AS CustomerSegment
FROM RFMScores AS r
INNER JOIN gold.Dim_Customers AS dc ON r.CustomerKey = dc.CustomerKey;
GO

-- 4. Product 80/20 Pareto View
CREATE OR ALTER VIEW gold.vw_Product_Pareto AS
WITH ItemMetrics AS (
    SELECT 
        dp.ProductKey,
        dp.Category,
        dp.SubCategory,
        dp.ProductName,
        SUM(fs.NetRevenue) AS TotalRevenue,
        COUNT(DISTINCT fs.OrderKey) AS TotalOrders,
        SUM(fs.Quantity) AS TotalSoldUnits
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Products AS dp ON fs.ProductKey = dp.ProductKey
    WHERE dp.ProductKey <> -1
      AND fs.DateKey <> -1
    GROUP BY dp.ProductKey, dp.Category, dp.SubCategory, dp.ProductName
),
ParetoCalc AS (
    SELECT 
        ProductKey,
        Category,
        SubCategory,
        ProductName,
        TotalOrders,
        TotalSoldUnits,
        TotalRevenue,
        TotalRevenue / NULLIF(SUM(TotalRevenue) OVER(), 0) AS RevenueShare,
        (TotalSoldUnits * 1.0) / NULLIF(SUM(TotalSoldUnits) OVER(), 0) AS UnitsShare,
        SUM(TotalRevenue) OVER (ORDER BY TotalRevenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(TotalRevenue) OVER(), 0) AS CumulativeRevenuePct,
        SUM(TotalSoldUnits * 1.0) OVER (ORDER BY TotalSoldUnits DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(TotalSoldUnits) OVER(), 0) AS CumulativeUnitsPct
    FROM ItemMetrics
)
SELECT 
    ProductKey,
    Category,
    SubCategory,
    ProductName,
    TotalOrders,
    CAST(TotalRevenue AS DECIMAL(18, 2)) AS TotalRevenue,
    CAST(RevenueShare * 100 AS DECIMAL(10, 1)) AS RevenueSharePct,
    CAST(CumulativeRevenuePct * 100 AS DECIMAL(10, 1)) AS CumulativeRevenuePct,
    TotalSoldUnits,
    CAST(UnitsShare * 100 AS DECIMAL(10, 1)) AS UnitsSharePct,
    CAST(CumulativeUnitsPct * 100 AS DECIMAL(10, 1)) AS CumulativeUnitsPct,
    CASE
        WHEN CumulativeRevenuePct <= 0.80 AND CumulativeUnitsPct <= 0.80 THEN 'Core Driver (Both)'
        WHEN CumulativeRevenuePct <= 0.80 THEN 'Top 80% Driver (Revenue)'
        WHEN CumulativeUnitsPct <= 0.80 THEN 'Top 80% Driver (Volume)'
        ELSE 'Bottom 20% Tail'
    END AS ParetoTier
FROM ParetoCalc;
GO

-- 5. Power BI Row-Level Security (RLS) Governance View
CREATE OR ALTER VIEW gold.vw_PowerBI_RLS_Access AS
SELECT 
    UserID,
    Username,
    EmployeeID,
    Role,
    RegionID,
    RegionName
FROM gold.Dim_Security;
GO