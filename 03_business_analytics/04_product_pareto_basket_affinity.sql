/* ============================================================================
   MODULE 4: PRODUCT, PRICING VARIANCE & MARKET BASKET AFFINITY
============================================================================ */

USE sls;
GO

-- 4.1A Pareto Analysis (80/20 Rule) - Category Level
WITH ItemMetrics AS (
    SELECT 
        dp.Category,
        SUM(fs.NetRevenue) AS TotalRevenue,
        COUNT(DISTINCT fs.OrderKey) AS TotalOrders,
        SUM(fs.Quantity) AS TotalSoldUnits,
        SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.OrderKey), 0) AS AvgRevenuePerOrder
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Products AS dp
        ON fs.ProductKey = dp.ProductKey
    WHERE dp.ProductKey <> -1
      AND fs.DateKey <> -1
    GROUP BY dp.Category
),
ParetoCalc AS (
    SELECT 
        Category,
        TotalOrders,
        TotalSoldUnits,
        TotalRevenue,
        AvgRevenuePerOrder,
        TotalRevenue / NULLIF(SUM(TotalRevenue) OVER(), 0) AS RevenueShare,
        (TotalSoldUnits * 1.0) / NULLIF(SUM(TotalSoldUnits) OVER(), 0) AS UnitsShare,
        SUM(TotalRevenue) OVER (ORDER BY TotalRevenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(TotalRevenue) OVER(), 0) AS CumulativeRevenuePct,
        SUM(TotalSoldUnits * 1.0) OVER (ORDER BY TotalSoldUnits DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(TotalSoldUnits) OVER(), 0) AS CumulativeUnitsPct
    FROM ItemMetrics
)
SELECT 
    Category,
    TotalOrders,
    CAST(TotalRevenue AS DECIMAL(18, 2)) AS TotalRevenue,
    CAST(AvgRevenuePerOrder AS DECIMAL(18, 2)) AS AvgRevenuePerOrder,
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
FROM ParetoCalc
ORDER BY TotalRevenue DESC;
GO

-- 4.1B Pareto Analysis (80/20 Rule) - SubCategory Level
WITH ItemMetrics AS (
    SELECT 
        dp.Subcategory,
        SUM(fs.NetRevenue) AS TotalRevenue,
        COUNT(DISTINCT fs.OrderKey) AS TotalOrders,
        SUM(fs.Quantity) AS TotalSoldUnits,
        SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.OrderKey), 0) AS AvgRevenuePerOrder
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Products AS dp
        ON fs.ProductKey = dp.ProductKey
    WHERE dp.ProductKey <> -1
      AND fs.DateKey <> -1
    GROUP BY dp.Subcategory
),
ParetoCalc AS (
    SELECT 
        Subcategory,
        TotalOrders,
        TotalSoldUnits,
        TotalRevenue,
        AvgRevenuePerOrder,
        TotalRevenue / NULLIF(SUM(TotalRevenue) OVER(), 0) AS RevenueShare,
        (TotalSoldUnits * 1.0) / NULLIF(SUM(TotalSoldUnits) OVER(), 0) AS UnitsShare,
        SUM(TotalRevenue) OVER (ORDER BY TotalRevenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(TotalRevenue) OVER(), 0) AS CumulativeRevenuePct,
        SUM(TotalSoldUnits * 1.0) OVER (ORDER BY TotalSoldUnits DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(TotalSoldUnits) OVER(), 0) AS CumulativeUnitsPct
    FROM ItemMetrics
)
SELECT 
    Subcategory,
    TotalOrders,
    CAST(TotalRevenue AS DECIMAL(18, 2)) AS TotalRevenue,
    CAST(AvgRevenuePerOrder AS DECIMAL(18, 2)) AS AvgRevenuePerOrder,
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
FROM ParetoCalc
ORDER BY TotalRevenue DESC;
GO

-- 4.1C Pareto Analysis (80/20 Rule) - ProductName Level
WITH ItemMetrics AS (
    SELECT 
        dp.ProductName,
        SUM(fs.NetRevenue) AS TotalRevenue,
        COUNT(DISTINCT fs.OrderKey) AS TotalOrders,
        SUM(fs.Quantity) AS TotalSoldUnits,
        SUM(fs.NetRevenue) / NULLIF(COUNT(DISTINCT fs.OrderKey), 0) AS AvgRevenuePerOrder
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Products AS dp
        ON fs.ProductKey = dp.ProductKey
    WHERE dp.ProductKey <> -1
      AND fs.DateKey <> -1
    GROUP BY dp.ProductName
),
ParetoCalc AS (
    SELECT 
        ProductName,
        TotalOrders,
        TotalSoldUnits,
        TotalRevenue,
        AvgRevenuePerOrder,
        TotalRevenue / NULLIF(SUM(TotalRevenue) OVER(), 0) AS RevenueShare,
        (TotalSoldUnits * 1.0) / NULLIF(SUM(TotalSoldUnits) OVER(), 0) AS UnitsShare,
        SUM(TotalRevenue) OVER (ORDER BY TotalRevenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(TotalRevenue) OVER(), 0) AS CumulativeRevenuePct,
        SUM(TotalSoldUnits * 1.0) OVER (ORDER BY TotalSoldUnits DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
            / NULLIF(SUM(TotalSoldUnits) OVER(), 0) AS CumulativeUnitsPct
    FROM ItemMetrics
)
SELECT 
    ProductName AS Product,
    TotalOrders,
    CAST(TotalRevenue AS DECIMAL(18, 2)) AS TotalRevenue,
    CAST(AvgRevenuePerOrder AS DECIMAL(18, 2)) AS AvgRevenuePerOrder,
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
FROM ParetoCalc
ORDER BY TotalRevenue DESC;
GO

-- 4.2A Price Realization & Catalog Variance Summary
WITH LineVariances AS (
    SELECT 
        dp.ProductKey,
        dp.Category,
        dp.Subcategory,
        dp.ProductName,
        dp.BasePrice,
        fs.Quantity,
        fs.UnitPrice AS ActualSoldPrice,
        (fs.UnitPrice - dp.BasePrice) * fs.Quantity AS LineRevenueVariance,
        CASE
            WHEN ABS(fs.UnitPrice - dp.BasePrice) < 0.01 THEN 'Exact Base Price'
            WHEN fs.UnitPrice < dp.BasePrice THEN 'Discounted / Below Base'
            ELSE 'Markup / Above Base'
        END AS VarianceType
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Products AS dp
        ON fs.ProductKey = dp.ProductKey
    WHERE fs.DateKey <> -1
      AND fs.ProductKey <> -1
      AND dp.BasePrice > 0
)
SELECT 
    Category,
    Subcategory,
    ProductName,
    CAST(MAX(BasePrice) AS DECIMAL(18, 2)) AS CatalogBasePrice,
    CAST(AVG(ActualSoldPrice) AS DECIMAL(18, 2)) AS AvgSoldPrice,
    CAST(MIN(ActualSoldPrice) AS DECIMAL(18, 2)) AS MinSoldPrice,
    CAST(MAX(ActualSoldPrice) AS DECIMAL(18, 2)) AS MaxSoldPrice,
    CAST((SUM(ActualSoldPrice * Quantity) / NULLIF(SUM(BasePrice * Quantity), 0)) * 100 AS DECIMAL(10, 1)) AS PriceRealizationPct,
    SUM(Quantity) AS TotalUnitsSold,
    SUM(CASE WHEN VarianceType = 'Discounted / Below Base' THEN 1 ELSE 0 END) AS BelowBaseLineCount,
    SUM(CASE WHEN VarianceType = 'Markup / Above Base' THEN 1 ELSE 0 END) AS AboveBaseLineCount,
    CAST(SUM(LineRevenueVariance) AS DECIMAL(18, 2)) AS TotalRevenueVariance
FROM LineVariances
GROUP BY 
    Category,
    Subcategory,
    ProductName
HAVING ABS(SUM(LineRevenueVariance)) > 0
ORDER BY TotalRevenueVariance ASC;
GO

-- 4.2B Top 50 Price Override & Leakage Audit Log
SELECT TOP 50
    fs.OrderKey,
    fs.DateKey,
    dp.Category,
    dp.ProductName,
    fs.Quantity,
    CAST(dp.BasePrice AS DECIMAL(18, 2)) AS CatalogBasePrice,
    CAST(fs.UnitPrice AS DECIMAL(18, 2)) AS ActualSoldPrice,
    CAST(fs.UnitPrice - dp.BasePrice AS DECIMAL(18, 2)) AS UnitPriceDiff,
    CAST(((fs.UnitPrice - dp.BasePrice) / NULLIF(dp.BasePrice, 0)) * 100 AS DECIMAL(10, 1)) AS VariancePct,
    CAST((fs.UnitPrice - dp.BasePrice) * fs.Quantity AS DECIMAL(18, 2)) AS TotalLineImpact,
    CASE 
        WHEN fs.UnitPrice = 0 THEN 'Free / $0 Override'
        WHEN fs.UnitPrice < dp.BasePrice * 0.50 THEN 'Severe Override (>50% Off)'
        WHEN fs.UnitPrice < dp.BasePrice THEN 'Unrecorded Price Reduction'
        WHEN fs.UnitPrice > dp.BasePrice THEN 'Over-Catalog Price / Outdated BasePrice'
    END AS AuditFlag
FROM gold.Fact_Sales AS fs
INNER JOIN gold.Dim_Products AS dp
    ON fs.ProductKey = dp.ProductKey
WHERE fs.DateKey <> -1
  AND fs.ProductKey <> -1
  AND ABS(fs.UnitPrice - dp.BasePrice) >= 0.01
ORDER BY ABS((fs.UnitPrice - dp.BasePrice) * fs.Quantity) DESC;
GO

-- 4.3 Market Basket / Product Affinity & Lift Analysis
WITH OrderProducts AS (
    SELECT DISTINCT
        fs.OrderKey,
        dp.ProductKey,
        dp.Category,
        dp.ProductName
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Products AS dp
        ON fs.ProductKey = dp.ProductKey
    WHERE fs.DateKey <> -1
      AND fs.ProductKey <> -1
),
TotalOrdersCount AS (
    SELECT COUNT(DISTINCT OrderKey) AS TotalOrders
    FROM OrderProducts
),
ProductPopularity AS (
    SELECT 
        ProductKey,
        COUNT(DISTINCT OrderKey) AS ProductOrders
    FROM OrderProducts
    GROUP BY ProductKey
),
ProductPairs AS (
    SELECT 
        a.ProductKey AS ProductA_Key,
        a.Category AS ProductA_Category,
        a.ProductName AS ProductA,
        b.ProductKey AS ProductB_Key,
        b.Category AS ProductB_Category,
        b.ProductName AS ProductB,
        COUNT(DISTINCT a.OrderKey) AS PairOrders
    FROM OrderProducts AS a
    INNER JOIN OrderProducts AS b
        ON a.OrderKey = b.OrderKey
       AND a.ProductKey < b.ProductKey
    GROUP BY 
        a.ProductKey, a.Category, a.ProductName,
        b.ProductKey, b.Category, b.ProductName
    HAVING COUNT(DISTINCT a.OrderKey) >= 5
)
SELECT TOP 25
    pp.ProductA_Category,
    pp.ProductA,
    pp.ProductB_Category,
    pp.ProductB,
    pp.PairOrders AS TimesBoughtTogether,
    pa.ProductOrders AS ProductA_Orders,
    pb.ProductOrders AS ProductB_Orders,
    CAST((pp.PairOrders * 1.0 / NULLIF(t.TotalOrders, 0)) * 100 AS DECIMAL(10, 2)) AS SupportPct,
    CAST((pp.PairOrders * 1.0 / NULLIF(pa.ProductOrders, 0)) * 100 AS DECIMAL(10, 1)) AS Confidence_A_to_B_Pct,
    CAST((pp.PairOrders * 1.0 / NULLIF(pb.ProductOrders, 0)) * 100 AS DECIMAL(10, 1)) AS Confidence_B_to_A_Pct,
    CAST(
        (pp.PairOrders * 1.0 / NULLIF(pa.ProductOrders, 0)) / NULLIF((pb.ProductOrders * 1.0 / NULLIF(t.TotalOrders, 0)), 0)
        AS DECIMAL(10, 2)
    ) AS LiftScore,
    CASE 
        WHEN ((pp.PairOrders * 1.0 / NULLIF(pa.ProductOrders, 0)) / NULLIF((pb.ProductOrders * 1.0 / NULLIF(t.TotalOrders, 0)), 0)) >= 2.0 
            THEN 'Strong Bundle Candidate (Lift >= 2.0)'
        WHEN ((pp.PairOrders * 1.0 / NULLIF(pa.ProductOrders, 0)) / NULLIF((pb.ProductOrders * 1.0 / NULLIF(t.TotalOrders, 0)), 0)) > 1.0 
            THEN 'Moderate Cross-Sell Affinity'
        ELSE 'Weak / Independent'
    END AS BundleRecommendation
FROM ProductPairs AS pp
INNER JOIN ProductPopularity AS pa
    ON pp.ProductA_Key = pa.ProductKey
INNER JOIN ProductPopularity AS pb
    ON pp.ProductB_Key = pb.ProductKey
CROSS JOIN TotalOrdersCount AS t
ORDER BY 
    LiftScore DESC,
    TimesBoughtTogether DESC;
GO

