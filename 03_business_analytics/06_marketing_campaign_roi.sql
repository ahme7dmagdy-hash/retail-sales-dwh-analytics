/* ============================================================================
   MODULE 6: MARKETING CAMPAIGN ATTRIBUTION & DISCOUNT ROI
============================================================================ */

USE sls;
GO

-- 6.1 Campaign Attribution & Daily Revenue Lift vs. Non-Campaign Baseline
WITH DailySalesByPeriod AS (
    SELECT 
        CASE 
            WHEN fs.CampaignKey <> -1 THEN 'Active Campaign Window'
            ELSE 'Baseline (Non-Campaign)'
        END AS SalesPeriodType,
        fs.DateKey,
        COUNT(DISTINCT fs.OrderKey) AS DailyOrders,
        SUM(fs.Quantity) AS DailyUnits,
        SUM(fs.NetRevenue) AS DailyNetRevenue
    FROM gold.Fact_Sales AS fs
    WHERE fs.DateKey <> -1
    GROUP BY 
        CASE 
            WHEN fs.CampaignKey <> -1 THEN 'Active Campaign Window'
            ELSE 'Baseline (Non-Campaign)'
        END,
        fs.DateKey
),
PeriodSummary AS (
    SELECT 
        SalesPeriodType,
        COUNT(DateKey) AS ActiveCalendarDays,
        SUM(DailyOrders) AS TotalOrders,
        SUM(DailyUnits) AS TotalUnits,
        CAST(SUM(DailyNetRevenue) AS DECIMAL(18, 2)) AS TotalNetRevenue,
        CAST(AVG(DailyNetRevenue) AS DECIMAL(18, 2)) AS AvgDailyRevenue,
        CAST(AVG(DailyOrders * 1.0) AS DECIMAL(10, 1)) AS AvgDailyOrders,
        CAST(AVG(DailyUnits * 1.0) AS DECIMAL(10, 1)) AS AvgDailyUnits,
        CAST(SUM(DailyNetRevenue) / NULLIF(SUM(DailyOrders), 0) AS DECIMAL(18, 2)) AS AvgOrderValue
    FROM DailySalesByPeriod
    GROUP BY SalesPeriodType
)
SELECT 
    SalesPeriodType,
    ActiveCalendarDays,
    TotalOrders,
    TotalUnits,
    TotalNetRevenue,
    AvgDailyRevenue,
    AvgDailyOrders,
    AvgDailyUnits,
    AvgOrderValue,
    CAST(
        ((AvgDailyRevenue - MAX(CASE WHEN SalesPeriodType = 'Baseline (Non-Campaign)' THEN AvgDailyRevenue END) OVER())
        / NULLIF(MAX(CASE WHEN SalesPeriodType = 'Baseline (Non-Campaign)' THEN AvgDailyRevenue END) OVER(), 0)) * 100
        AS DECIMAL(10, 1)
    ) AS DailyRevenueLiftPct,
    CAST(
        ((AvgDailyOrders - MAX(CASE WHEN SalesPeriodType = 'Baseline (Non-Campaign)' THEN AvgDailyOrders END) OVER())
        / NULLIF(MAX(CASE WHEN SalesPeriodType = 'Baseline (Non-Campaign)' THEN AvgDailyOrders END) OVER(), 0)) * 100
        AS DECIMAL(10, 1)
    ) AS DailyOrderLiftPct
FROM PeriodSummary
ORDER BY AvgDailyRevenue DESC;
GO

-- 6.2 Campaign Duration Efficiency & Daily Return Ranking
WITH CampaignPerformance AS (
    SELECT 
        dc.CampaignKey,
        dc.CampaignName,
        dc.StartDate,
        dc.EndDate,
        DATEDIFF(DAY, dc.StartDate, dc.EndDate) + 1 AS ScheduledDurationDays,
        COUNT(DISTINCT fs.DateKey) AS DaysWithRecordedSales,
        COUNT(DISTINCT fs.OrderKey) AS TotalOrders,
        COALESCE(SUM(fs.Quantity), 0) AS TotalUnitsSold,
        COALESCE(SUM(fs.NetRevenue), 0) AS TotalNetRevenue
    FROM gold.Dim_Campaign AS dc
    LEFT JOIN gold.Fact_Sales AS fs
        ON dc.CampaignKey = fs.CampaignKey
       AND fs.DateKey <> -1
    WHERE dc.CampaignKey <> -1
    GROUP BY 
        dc.CampaignKey,
        dc.CampaignName,
        dc.StartDate,
        dc.EndDate
)
SELECT 
    DENSE_RANK() OVER (ORDER BY (TotalNetRevenue / NULLIF(ScheduledDurationDays, 0)) DESC) AS DailyReturnRank,
    CampaignName,
    StartDate,
    EndDate,
    ScheduledDurationDays,
    DaysWithRecordedSales,
    TotalOrders,
    TotalUnitsSold,
    CAST(TotalNetRevenue AS DECIMAL(18, 2)) AS TotalNetRevenue,
    CAST(TotalNetRevenue / NULLIF(ScheduledDurationDays, 0) AS DECIMAL(18, 2)) AS RevenuePerCampaignDay,
    CAST((TotalOrders * 1.0) / NULLIF(ScheduledDurationDays, 0) AS DECIMAL(10, 1)) AS OrdersPerCampaignDay
FROM CampaignPerformance
ORDER BY DailyReturnRank ASC;
GO

-- 6.3 Promotional Discount Efficiency (Incremental Volume vs. Margin Dilution)
WITH BaselineVelocity AS (
    SELECT 
        CAST((SUM(Quantity) * 1.0) / NULLIF(COUNT(DISTINCT DateKey), 0) AS DECIMAL(18, 4)) AS BaselineDailyUnits
    FROM gold.Fact_Sales
    WHERE DateKey <> -1
      AND CampaignKey = -1
),
CampaignMetrics AS (
    SELECT 
        dc.CampaignKey,
        dc.CampaignName,
        DATEDIFF(DAY, dc.StartDate, dc.EndDate) + 1 AS DurationDays,
        SUM(fs.Quantity) AS CampaignUnitsSold,
        CAST((SUM(fs.Quantity) * 1.0) / NULLIF(DATEDIFF(DAY, dc.StartDate, dc.EndDate) + 1, 0) AS DECIMAL(18, 4)) AS CampaignDailyUnits,
        SUM(fs.NetRevenue) AS CampaignNetRevenue,
        SUM(COALESCE(fs.DiscountAmount, 0)) AS TotalDiscountGiven
    FROM gold.Dim_Campaign AS dc
    INNER JOIN gold.Fact_Sales AS fs
        ON dc.CampaignKey = fs.CampaignKey
    WHERE dc.CampaignKey <> -1
      AND fs.DateKey <> -1
    GROUP BY 
        dc.CampaignKey,
        dc.CampaignName,
        dc.StartDate,
        dc.EndDate
)
SELECT 
    cm.CampaignName,
    cm.DurationDays,
    cm.CampaignUnitsSold,
    CAST(cm.CampaignDailyUnits AS DECIMAL(10, 1)) AS CampaignDailyUnits,
    CAST(bv.BaselineDailyUnits AS DECIMAL(10, 1)) AS BaselineDailyUnits,
    CAST(cm.CampaignUnitsSold - (bv.BaselineDailyUnits * cm.DurationDays) AS DECIMAL(12, 1)) AS IncrementalUnitsSold,
    CAST(((cm.CampaignDailyUnits - bv.BaselineDailyUnits) / NULLIF(bv.BaselineDailyUnits, 0)) * 100 AS DECIMAL(10, 1)) AS DailyVolumeLiftPct,
    CAST(cm.CampaignNetRevenue AS DECIMAL(18, 2)) AS CampaignNetRevenue,
    CAST(cm.TotalDiscountGiven AS DECIMAL(18, 2)) AS TotalDiscountGiven,
    CAST(
        cm.TotalDiscountGiven / NULLIF(
            CASE 
                WHEN cm.CampaignUnitsSold > (bv.BaselineDailyUnits * cm.DurationDays) 
                THEN cm.CampaignUnitsSold - (bv.BaselineDailyUnits * cm.DurationDays) 
            END, 0
        ) AS DECIMAL(18, 2)
    ) AS DiscountCostPerIncrementalUnit,
    CAST((cm.TotalDiscountGiven / NULLIF(cm.CampaignNetRevenue + cm.TotalDiscountGiven, 0)) * 100 AS DECIMAL(10, 1)) AS EffectiveDiscountPct,
    CASE
        WHEN cm.CampaignDailyUnits > bv.BaselineDailyUnits * 1.15 
             AND (cm.TotalDiscountGiven / NULLIF(cm.CampaignNetRevenue + cm.TotalDiscountGiven, 0)) <= 0.20
            THEN 'High-Efficiency Growth (Strong Volume, Controlled Discount)'
        WHEN cm.CampaignDailyUnits > bv.BaselineDailyUnits * 1.15 
             AND (cm.TotalDiscountGiven / NULLIF(cm.CampaignNetRevenue + cm.TotalDiscountGiven, 0)) > 0.20
            THEN 'Volume Driver / Heavy Margin Cost'
        WHEN cm.CampaignDailyUnits <= bv.BaselineDailyUnits 
             AND cm.TotalDiscountGiven > 0
            THEN 'Margin Dilution (Discounted Without Volume Lift)'
        ELSE 'Neutral / Organic Pace'
    END AS CampaignEfficiencyVerdict
FROM CampaignMetrics AS cm
CROSS JOIN BaselineVelocity AS bv
ORDER BY IncrementalUnitsSold DESC;
GO