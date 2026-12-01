/* ============================================================================
   MODULE 7: REGIONAL QUOTA ATTAINMENT & WAREHOUSE INVENTORY DIAGNOSTICS
   Covers: Budget vs. Actual Regional Targets, Stockout Root-Cause, & RLS Audit
============================================================================ */

USE sls;
GO

-- 7.1 Regional Sales Target vs. Actual Attainment (Executive Scorecard)
SELECT 
    RegionName,
    COUNT(TargetMonth) AS TargetMonthsTracked,
    CAST(SUM(TargetRevenue) AS DECIMAL(18, 2)) AS TotalTargetRevenue,
    CAST(SUM(ActualNetRevenue) AS DECIMAL(18, 2)) AS TotalActualRevenue,
    CAST(SUM(VarianceToTarget) AS DECIMAL(18, 2)) AS NetTargetVariance,
    CAST((SUM(ActualNetRevenue) / NULLIF(SUM(TargetRevenue), 0)) * 100 AS DECIMAL(10, 1)) AS OverallQuotaAttainmentPct,
    SUM(CASE WHEN AttainmentStatus = 'Target Achieved' THEN 1 ELSE 0 END) AS MonthsTargetHit
FROM gold.vw_Regional_Target_Attainment
GROUP BY RegionName
ORDER BY OverallQuotaAttainmentPct DESC;
GO

-- 7.2 Monthly Quota Attainment Trend by Region
SELECT 
    RegionName,
    TargetMonth,
    TargetRevenue,
    ActualNetRevenue,
    VarianceToTarget,
    QuotaAttainmentPct,
    AttainmentStatus
FROM gold.vw_Regional_Target_Attainment
ORDER BY RegionName ASC, TargetMonth ASC;
GO

-- 7.3 Warehouse Stockout vs. Picking Bottleneck Root-Cause Summary
SELECT 
    InventoryDiagnosis,
    COUNT(ProductKey) AS AffectedSKUCount,
    SUM(TotalOnHandUnits) AS TotalWarehouseStock,
    SUM(UnfulfilledBacklogUnits) AS TotalUnfulfilledUnits,
    CAST(SUM(UnfulfilledRevenueAtRisk) AS DECIMAL(18, 2)) AS TotalRevenueAtRisk
FROM gold.vw_Inventory_Fulfillment_Risk
GROUP BY InventoryDiagnosis
ORDER BY TotalRevenueAtRisk DESC;
GO

-- 7.4 Top 20 SKUs with Unfulfilled Backlog & Warehouse Stock Breakdown
SELECT TOP 20
    Category,
    SubCategory,
    ProductName,
    ActiveWarehouses,
    TotalOnHandUnits,
    TotalOrderedUnits,
    TotalBilledUnits,
    UnfulfilledBacklogUnits,
    UnfulfilledRevenueAtRisk,
    InventoryDiagnosis
FROM gold.vw_Inventory_Fulfillment_Risk
WHERE UnfulfilledBacklogUnits > 0
ORDER BY UnfulfilledRevenueAtRisk DESC;
GO

-- 7.5 Row-Level Security (RLS) Regional Access Coverage Audit
SELECT 
    Role,
    RegionName,
    COUNT(DISTINCT UserID) AS AuthorizedUsers,
    STRING_AGG(Username, ', ') WITHIN GROUP (ORDER BY Username) AS UserList
FROM gold.vw_PowerBI_RLS_Access
GROUP BY Role, RegionName
ORDER BY Role ASC, RegionName ASC;
GO