/* ============================================================================
   MODULE 5: SUPPLY CHAIN, FULFILLMENT SLAS, CARRIERS & AR AGING
============================================================================ */

USE sls;
GO

-- 5.1A Fulfillment Gap (Ordered vs. Billed Quantity) - Category Level
SELECT 
    dp.Category,
    COUNT(DISTINCT fs.OrderKey) AS TotalOrders,
    SUM(fs.Quantity) AS OrderedUnits,
    SUM(fs.BilledQuantity) AS BilledUnits,
    SUM(fs.Quantity - fs.BilledQuantity) AS UnfulfilledUnits,
    CAST((SUM(fs.BilledQuantity) * 1.0 / NULLIF(SUM(fs.Quantity), 0)) * 100 AS DECIMAL(10, 2)) AS FillRatePct,
    SUM(CASE WHEN fs.Quantity <> fs.BilledQuantity THEN 1 ELSE 0 END) AS DiscrepantOrderLines,
    CAST(SUM((fs.Quantity - fs.BilledQuantity) * fs.UnitPrice) AS DECIMAL(18, 2)) AS UnfulfilledRevenueImpact
FROM gold.Fact_Sales AS fs
INNER JOIN gold.Dim_Products AS dp
    ON fs.ProductKey = dp.ProductKey
WHERE fs.DateKey <> -1
  AND fs.ProductKey <> -1
GROUP BY dp.Category
ORDER BY UnfulfilledUnits DESC;
GO

-- 5.1B Fulfillment Gap Root-Cause Breakdown - Product Level
WITH ProductFulfillment AS (
    SELECT 
        dp.Category,
        dp.Subcategory,
        dp.ProductName,
        COUNT(DISTINCT fs.OrderKey) AS TotalOrders,
        SUM(fs.Quantity) AS OrderedUnits,
        SUM(fs.BilledQuantity) AS BilledUnits,
        SUM(fs.Quantity - fs.BilledQuantity) AS NetUnfulfilledUnits,
        SUM(CASE WHEN fs.BilledQuantity = 0 AND fs.Quantity > 0 THEN 1 ELSE 0 END) AS FullStockoutLines,
        SUM(CASE WHEN fs.BilledQuantity > 0 AND fs.BilledQuantity < fs.Quantity THEN 1 ELSE 0 END) AS PartialCancelLines,
        SUM(CASE WHEN fs.BilledQuantity > fs.Quantity THEN 1 ELSE 0 END) AS OverBilledLines,
        SUM((fs.Quantity - fs.BilledQuantity) * fs.UnitPrice) AS UnfulfilledRevenueImpact
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Products AS dp
        ON fs.ProductKey = dp.ProductKey
    WHERE fs.DateKey <> -1
      AND fs.ProductKey <> -1
    GROUP BY 
        dp.Category,
        dp.Subcategory,
        dp.ProductName
)
SELECT 
    Category,
    Subcategory,
    ProductName,
    TotalOrders,
    OrderedUnits,
    BilledUnits,
    NetUnfulfilledUnits,
    CAST((BilledUnits * 1.0 / NULLIF(OrderedUnits, 0)) * 100 AS DECIMAL(10, 1)) AS FillRatePct,
    FullStockoutLines,
    PartialCancelLines,
    OverBilledLines,
    CAST(UnfulfilledRevenueImpact AS DECIMAL(18, 2)) AS UnfulfilledRevenueImpact,
    CASE 
        WHEN OverBilledLines > 0 AND NetUnfulfilledUnits < 0 THEN 'Audit: Over-Billed Anomaly'
        WHEN FullStockoutLines > PartialCancelLines THEN 'Primary: Complete Stockouts'
        WHEN PartialCancelLines > 0 THEN 'Primary: Partial Fulfillment / Short-Ship'
        ELSE 'Mixed Discrepancy'
    END AS PrimaryGapDriver
FROM ProductFulfillment
WHERE OrderedUnits <> BilledUnits
ORDER BY NetUnfulfilledUnits DESC;
GO

-- 5.2A Fulfillment SLA & Lead Time Tracking - Company Overall
WITH TimeTracking AS (
    SELECT DISTINCT
        OrderKey,
        DATEDIFF(DAY, OrderDate, ShipDate) * 1.0 AS DaysToShip,
        DATEDIFF(DAY, OrderDate, InvoiceDate) * 1.0 AS DaysToInvoice,
        DATEDIFF(DAY, InvoiceDate, PaymentDate) * 1.0 AS InvoiceToPay
    FROM gold.Fact_Sales
    WHERE DateKey <> -1
)
SELECT 
    COUNT(OrderKey) AS TotalOrders,
    CAST(AVG(DaysToShip) AS DECIMAL(10, 1)) AS AvgDaysToShip,
    CAST(AVG(DaysToInvoice) AS DECIMAL(10, 1)) AS AvgDaysToInvoice,
    CAST(AVG(InvoiceToPay) AS DECIMAL(10, 1)) AS AvgDaysToPay_DSO
FROM TimeTracking;
GO

-- 5.2B Fulfillment SLA & Lead Time Tracking - By Channel
WITH TimeTracking AS (
    SELECT DISTINCT
        fs.OrderKey,
        fs.OrderFlagKey,
        DATEDIFF(DAY, fs.OrderDate, fs.ShipDate) * 1.0 AS DaysToShip,
        DATEDIFF(DAY, fs.OrderDate, fs.InvoiceDate) * 1.0 AS DaysToInvoice,
        DATEDIFF(DAY, fs.InvoiceDate, fs.PaymentDate) * 1.0 AS InvoiceToPay
    FROM gold.Fact_Sales AS fs
    WHERE fs.DateKey <> -1
      AND fs.OrderFlagKey <> -1
)
SELECT 
    dof.Channel,
    COUNT(tt.OrderKey) AS TotalOrders,
    CAST(AVG(tt.DaysToShip) AS DECIMAL(10, 1)) AS AvgDaysToShip,
    CAST(AVG(tt.DaysToInvoice) AS DECIMAL(10, 1)) AS AvgDaysToInvoice,
    CAST(AVG(tt.InvoiceToPay) AS DECIMAL(10, 1)) AS AvgDaysToPay_DSO
FROM TimeTracking AS tt
INNER JOIN gold.Dim_Order_Flags AS dof
    ON tt.OrderFlagKey = dof.OrderFlagKey
GROUP BY dof.Channel
ORDER BY AvgDaysToShip ASC;
GO

-- 5.2C Fulfillment SLA & Lead Time Tracking - By Region
WITH TimeTracking AS (
    SELECT DISTINCT
        fs.OrderKey,
        fs.CustomerKey,
        DATEDIFF(DAY, fs.OrderDate, fs.ShipDate) * 1.0 AS DaysToShip,
        DATEDIFF(DAY, fs.OrderDate, fs.InvoiceDate) * 1.0 AS DaysToInvoice,
        DATEDIFF(DAY, fs.InvoiceDate, fs.PaymentDate) * 1.0 AS InvoiceToPay
    FROM gold.Fact_Sales AS fs
    WHERE fs.DateKey <> -1
      AND fs.CustomerKey <> -1
)
SELECT 
    dc.Region,
    COUNT(tt.OrderKey) AS TotalOrders,
    CAST(AVG(tt.DaysToShip) AS DECIMAL(10, 1)) AS AvgDaysToShip,
    CAST(AVG(tt.DaysToInvoice) AS DECIMAL(10, 1)) AS AvgDaysToInvoice,
    CAST(AVG(tt.InvoiceToPay) AS DECIMAL(10, 1)) AS AvgDaysToPay_DSO
FROM TimeTracking AS tt
INNER JOIN gold.Dim_Customers AS dc
    ON tt.CustomerKey = dc.CustomerKey
GROUP BY dc.Region
ORDER BY AvgDaysToShip ASC;
GO

-- 5.3 Carrier Performance Benchmarking
WITH CarrierOrders AS (
    SELECT DISTINCT
        fs.OrderKey,
        dof.Carrier,
        dof.Status AS OrderStatus,
        fs.ShipDate,
        DATEDIFF(DAY, fs.OrderDate, fs.ShipDate) * 1.0 AS ShippingLeadTimeDays
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Order_Flags AS dof
        ON fs.OrderFlagKey = dof.OrderFlagKey
    WHERE fs.DateKey <> -1
      AND fs.OrderFlagKey <> -1
)
SELECT 
    Carrier,
    COUNT(OrderKey) AS TotalOrders,
    COUNT(ShipDate) AS TotalShippedOrders,
    CAST(AVG(ShippingLeadTimeDays) AS DECIMAL(10, 1)) AS AvgShippingLeadTimeDays,
    CAST(
        (SUM(CASE WHEN OrderStatus = 'Cancelled' THEN 1.0 ELSE 0.0 END) / NULLIF(COUNT(OrderKey), 0)) * 100 
        AS DECIMAL(10, 1)
    ) AS CancellationRatePct,
    CAST(
        (SUM(CASE WHEN OrderStatus = 'Delayed' OR ShippingLeadTimeDays > 3 THEN 1.0 ELSE 0.0 END) / NULLIF(COUNT(OrderKey), 0)) * 100 
        AS DECIMAL(10, 1)
    ) AS DelayRatePct
FROM CarrierOrders
GROUP BY Carrier
ORDER BY TotalShippedOrders DESC;
GO

-- 5.4A Accounts Receivable (AR) & Unpaid Orders Aging - Bucket Summary
WITH CutoffDate AS (
    SELECT MAX(COALESCE(InvoiceDate, OrderDate)) AS AsOfDate
    FROM gold.Fact_Sales
    WHERE DateKey <> -1
),
OpenReceivables AS (
    SELECT 
        fs.OrderKey,
        fs.CustomerKey,
        DATEDIFF(DAY, COALESCE(fs.InvoiceDate, fs.OrderDate), c.AsOfDate) AS DaysPastDue,
        SUM(fs.NetRevenue) AS OpenBalance
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Order_Flags AS dof
        ON fs.OrderFlagKey = dof.OrderFlagKey
    CROSS JOIN CutoffDate AS c
    WHERE fs.DateKey <> -1
      AND dof.Status <> 'Cancelled'
      AND (fs.PaymentDate IS NULL OR fs.PaymentID = 'Unknown')
    GROUP BY 
        fs.OrderKey,
        fs.CustomerKey,
        COALESCE(fs.InvoiceDate, fs.OrderDate),
        c.AsOfDate
),
BucketedAR AS (
    SELECT 
        OrderKey,
        CustomerKey,
        DaysPastDue,
        OpenBalance,
        CASE
            WHEN DaysPastDue <= 30 THEN '0-30 Days (Current)'
            WHEN DaysPastDue BETWEEN 31 AND 60 THEN '31-60 Days Past Due'
            WHEN DaysPastDue BETWEEN 61 AND 90 THEN '61-90 Days Past Due'
            ELSE '90+ Days (Severe Delinquency)'
        END AS AgingBucket,
        CASE
            WHEN DaysPastDue <= 30 THEN 1
            WHEN DaysPastDue BETWEEN 31 AND 60 THEN 2
            WHEN DaysPastDue BETWEEN 61 AND 90 THEN 3
            ELSE 4
        END AS BucketSortOrder
    FROM OpenReceivables
)
SELECT 
    AgingBucket,
    COUNT(DISTINCT OrderKey) AS UnpaidOrderCount,
    COUNT(DISTINCT CustomerKey) AS AffectedCustomers,
    CAST(SUM(OpenBalance) AS DECIMAL(18, 2)) AS TotalOpenBalance,
    CAST((SUM(OpenBalance) / NULLIF(SUM(SUM(OpenBalance)) OVER(), 0)) * 100 AS DECIMAL(10, 1)) AS ShareOfTotalAR_Pct,
    CAST(AVG(DaysPastDue * 1.0) AS DECIMAL(10, 1)) AS AvgDaysOpen
FROM BucketedAR
GROUP BY 
    AgingBucket,
    BucketSortOrder
ORDER BY BucketSortOrder ASC;
GO

-- 5.4B Accounts Receivable (AR) - Top 25 Delinquent Customers Priority List
WITH CutoffDate AS (
    SELECT MAX(COALESCE(InvoiceDate, OrderDate)) AS AsOfDate
    FROM gold.Fact_Sales
    WHERE DateKey <> -1
),
OpenReceivables AS (
    SELECT 
        fs.OrderKey,
        fs.CustomerKey,
        DATEDIFF(DAY, COALESCE(fs.InvoiceDate, fs.OrderDate), c.AsOfDate) AS DaysPastDue,
        SUM(fs.NetRevenue) AS OpenBalance
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Order_Flags AS dof
        ON fs.OrderFlagKey = dof.OrderFlagKey
    CROSS JOIN CutoffDate AS c
    WHERE fs.DateKey <> -1
      AND fs.CustomerKey <> -1
      AND dof.Status <> 'Cancelled'
      AND (fs.PaymentDate IS NULL OR fs.PaymentID = 'Unknown')
    GROUP BY 
        fs.OrderKey,
        fs.CustomerKey,
        COALESCE(fs.InvoiceDate, fs.OrderDate),
        c.AsOfDate
)
SELECT TOP 25
    dc.CustomerKey,
    dc.FullName AS CustomerName,
    dc.Region,
    COUNT(DISTINCT o.OrderKey) AS OpenOrders,
    MAX(o.DaysPastDue) AS MaxDaysOverdue,
    CAST(SUM(CASE WHEN o.DaysPastDue <= 30 THEN o.OpenBalance ELSE 0 END) AS DECIMAL(18, 2)) AS Current_0_30,
    CAST(SUM(CASE WHEN o.DaysPastDue BETWEEN 31 AND 60 THEN o.OpenBalance ELSE 0 END) AS DECIMAL(18, 2)) AS PastDue_31_60,
    CAST(SUM(CASE WHEN o.DaysPastDue BETWEEN 61 AND 90 THEN o.OpenBalance ELSE 0 END) AS DECIMAL(18, 2)) AS PastDue_61_90,
    CAST(SUM(CASE WHEN o.DaysPastDue > 90 THEN o.OpenBalance ELSE 0 END) AS DECIMAL(18, 2)) AS Delinquent_90_Plus,
    CAST(SUM(o.OpenBalance) AS DECIMAL(18, 2)) AS TotalOpenBalance
FROM OpenReceivables AS o
INNER JOIN gold.Dim_Customers AS dc
    ON o.CustomerKey = dc.CustomerKey
GROUP BY 
    dc.CustomerKey,
    dc.FullName,
    dc.Region
ORDER BY 
    Delinquent_90_Plus DESC,
    TotalOpenBalance DESC;
GO

-- 5.5 Channel & Payment Method Preferences Cross-Tab
WITH OrderBasket AS (
    SELECT 
        fs.OrderKey,
        dof.Channel,
        dof.PayMethod,
        dof.Status AS OrderStatus,
        SUM(fs.NetRevenue) AS OrderRevenue,
        SUM(fs.Quantity) AS BasketUnits
    FROM gold.Fact_Sales AS fs
    INNER JOIN gold.Dim_Order_Flags AS dof
        ON fs.OrderFlagKey = dof.OrderFlagKey
    WHERE fs.DateKey <> -1
      AND fs.OrderFlagKey <> -1
    GROUP BY 
        fs.OrderKey,
        dof.Channel,
        dof.PayMethod,
        dof.Status
)
SELECT 
    Channel,
    PayMethod,
    COUNT(OrderKey) AS TotalOrders,
    SUM(CASE WHEN OrderStatus IN ('Completed', 'Delivered') THEN 1 ELSE 0 END) AS CompletedOrders,
    SUM(CASE WHEN OrderStatus = 'Cancelled' THEN 1 ELSE 0 END) AS CancelledOrders,
    SUM(CASE WHEN OrderStatus NOT IN ('Completed', 'Delivered', 'Cancelled') THEN 1 ELSE 0 END) AS PendingOrOtherOrders,
    CAST(
        (SUM(CASE WHEN OrderStatus IN ('Completed', 'Delivered') THEN 1.0 ELSE 0.0 END) / NULLIF(COUNT(OrderKey), 0)) * 100 
        AS DECIMAL(10, 1)
    ) AS CompletionRatePct,
    CAST(
        (COUNT(OrderKey) * 1.0 / NULLIF(SUM(COUNT(OrderKey)) OVER (PARTITION BY Channel), 0)) * 100 
        AS DECIMAL(10, 1)
    ) AS ChannelUsageSharePct,
    CAST(SUM(CASE WHEN OrderStatus IN ('Completed', 'Delivered') THEN OrderRevenue ELSE 0 END) AS DECIMAL(18, 2)) AS CompletedRevenue,
    CAST(AVG(CASE WHEN OrderStatus IN ('Completed', 'Delivered') THEN OrderRevenue END) AS DECIMAL(18, 2)) AS AvgCompletedBasketSize,
    CAST(AVG(CASE WHEN OrderStatus IN ('Completed', 'Delivered') THEN BasketUnits * 1.0 END) AS DECIMAL(10, 1)) AS AvgCompletedBasketUnits
FROM OrderBasket
GROUP BY 
    Channel,
    PayMethod
ORDER BY 
    Channel ASC,
    TotalOrders DESC;
GO
