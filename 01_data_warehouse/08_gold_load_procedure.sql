/* ============================================================================
   SCRIPT:  08_gold_star_schema_load.sql
   PURPOSE: Refresh and load all Gold Dimensions (including -1 Unknown members)
            and Gold Fact tables from cleansed Silver tables
============================================================================ */

USE sls;
GO

SET NOCOUNT ON;

-- 1. Clean tables in reverse dependency order (Child Facts first, then Parent Dims)
DELETE FROM gold.Fact_Sales;
DELETE FROM gold.Fact_ExchangeRates;

DELETE FROM gold.Dim_Customers;
DELETE FROM gold.Dim_Campaign;
DELETE FROM gold.Dim_Products;
DELETE FROM gold.Dim_Order_Flags;
DELETE FROM gold.Dim_Date;

DBCC CHECKIDENT ('gold.Fact_Sales', RESEED, 0);
DBCC CHECKIDENT ('gold.Fact_ExchangeRates', RESEED, 0);
DBCC CHECKIDENT ('gold.Dim_Customers', RESEED, 0);
DBCC CHECKIDENT ('gold.Dim_Campaign', RESEED, 0);
DBCC CHECKIDENT ('gold.Dim_Products', RESEED, 0);
DBCC CHECKIDENT ('gold.Dim_Order_Flags', RESEED, 0);
GO

-- 2. Populate Dim_Customers
INSERT INTO gold.Dim_Customers (
    CustomerID, FirstName, LastName, FullName, BirthDate,
    Email, Phone, Region, City, Street, ZipCode
)
SELECT 
    cm.CustomerID,
    ISNULL(cm.FirstName, 'Unknown'),
    ISNULL(cm.LastName, 'Unknown'),
    CASE 
        WHEN cm.FirstName IS NULL AND cm.LastName IS NULL THEN 'Unknown Customer'
        WHEN cm.FirstName IS NULL THEN cm.LastName
        WHEN cm.LastName  IS NULL THEN cm.FirstName
        ELSE CONCAT(cm.FirstName, ' ', cm.LastName)
    END,
    cm.DOB,
    ISNULL(cc.Email, 'Not Provided'),
    ISNULL(cc.Phone, 'Not Provided'),
    ISNULL(r.RegionName, 'Unknown Region'),
    ISNULL(c.CityName, 'Unknown City'),
    ISNULL(ad.Street, 'Unknown Street'),
    ISNULL(TRY_CAST(ad.ZipCode AS INT), 0)
FROM silver.CUST_MASTER AS cm
LEFT JOIN silver.Address AS ad 
    ON cm.AddressID = ad.AddressID
INNER JOIN silver.customer_contacts AS cc 
    ON cm.CustomerID = cc.CustomerID
LEFT JOIN silver.cities AS c 
    ON ad.CityID = c.CityID
LEFT JOIN silver.regions AS r 
    ON c.RegionID = r.RegionID
WHERE cc.IsPrimary = 1
ORDER BY cm.CustomerID;

SET IDENTITY_INSERT gold.Dim_Customers ON;
INSERT INTO gold.Dim_Customers (
    CustomerKey, CustomerID, FirstName, LastName, FullName,
    BirthDate, Email, Phone, Region, City, Street, ZipCode
)
VALUES (
    -1, 'UNKNOWN', 'Unknown', 'Customer', 'Unknown Customer',
    NULL, 'Not Provided', 'Not Provided', 'Unknown Region', 'Unknown City', 'Unknown Street', 0
);
SET IDENTITY_INSERT gold.Dim_Customers OFF;
GO

-- 3. Populate Dim_Campaign
INSERT INTO gold.Dim_Campaign (CampaignID, CampaignName, StartDate, EndDate)
SELECT
    CampaignID,
    CASE 
        WHEN CampaignName IS NULL THEN CONCAT('Promo ', SUBSTRING(CampaignID, 6, LEN(CampaignID)))
        ELSE CampaignName
    END,
    StartDate,
    COALESCE(EndDate, DATEADD(DAY, 7, StartDate))
FROM silver.CAMPAIGN_LOG
ORDER BY CampaignID;

SET IDENTITY_INSERT gold.Dim_Campaign ON;
INSERT INTO gold.Dim_Campaign (CampaignKey, CampaignID, CampaignName, StartDate, EndDate)
VALUES (-1, 'UNKNOWN', 'No Campaign', '1900-01-01', '1900-01-01');
SET IDENTITY_INSERT gold.Dim_Campaign OFF;
GO

-- 4. Populate Dim_Products (Pre-aggregate fallback unit price to prevent fan-out)
WITH ProductFallbackPrice AS (
    SELECT 
        ProductKey, 
        MAX(UnitPrice) AS TypicalUnitPrice
    FROM silver.order_line_items
    WHERE UnitPrice > 0
    GROUP BY ProductKey
)
INSERT INTO gold.Dim_Products (ProductID, ProductName, Category, SubCategory, BasePrice)
SELECT
    p.ProductKey,
    COALESCE(p.ProductName, 'Unknown Product'),
    COALESCE(s.ParentCategory, 'Unknown'),
    COALESCE(s.SubCategoryName, 'Unknown'),
    COALESCE(p.BasePrice, pfp.TypicalUnitPrice, 0.00)
FROM silver.products AS p
LEFT JOIN silver.subcategories AS s 
    ON p.SubcatID = s.SubcatID
LEFT JOIN ProductFallbackPrice AS pfp
    ON p.ProductKey = pfp.ProductKey;

SET IDENTITY_INSERT gold.Dim_Products ON;
INSERT INTO gold.Dim_Products (ProductKey, ProductID, ProductName, Category, SubCategory, BasePrice)
VALUES (-1, 'UNKNOWN', 'Unknown Product', 'Unknown', 'Unknown', 0.00);
SET IDENTITY_INSERT gold.Dim_Products OFF;
GO

-- 5. Populate Dim_Order_Flags (1-to-1 per OrderID to eliminate join fan-outs)
WITH DimOrders AS (
    SELECT * FROM silver.ORDERS_2025
    UNION ALL
    SELECT * FROM silver.ORDERS_2026
),
OrderFlagsDedup AS (
    SELECT 
        o.OrderID,
        COALESCE(dm.OrderChannel, 'Unknown') AS Channel,
        COALESCE(o.Status, 'Unknown') AS Status,
        COALESCE(s.Carrier, 'Unknown') AS Carrier,
        COALESCE(p.PaymentMethod, 'Unknown') AS PayMethod,
        ROW_NUMBER() OVER (PARTITION BY o.OrderID ORDER BY o.OrderID) AS rn
    FROM DimOrders AS o
    LEFT JOIN silver.shipments AS s 
        ON o.OrderID = s.OrderID
    LEFT JOIN silver.dim_order AS dm 
        ON o.OrderTypeID = dm.OrderTypeID
    LEFT JOIN silver.INVOICES AS i 
        ON o.OrderID = i.OrderID
    LEFT JOIN silver.payments AS p 
        ON i.InvoiceID = p.InvoiceID
)
INSERT INTO gold.Dim_Order_Flags (OrderID, Channel, Status, Carrier, PayMethod)
SELECT OrderID, Channel, Status, Carrier, PayMethod
FROM OrderFlagsDedup
WHERE rn = 1;

SET IDENTITY_INSERT gold.Dim_Order_Flags ON;
INSERT INTO gold.Dim_Order_Flags (OrderFlagKey, OrderID, Channel, Status, Carrier, PayMethod)
VALUES (-1, 'UNKNOWN', 'Unknown', 'Unknown', 'Unknown', 'Unknown');
SET IDENTITY_INSERT gold.Dim_Order_Flags OFF;
GO

-- 6. Populate Dim_Date (2020-01-01 to 2035-12-31 + -1 Unknown member)
DECLARE @StartDate DATE = '2020-01-01';
DECLARE @EndDate   DATE = '2035-12-31';

WHILE @StartDate <= @EndDate
BEGIN
    INSERT INTO gold.Dim_Date (
        DateKey, FullDate, CalendarYear, CalendarQuarter,
        CalendarMonth, MonthName, DayOfMonth, DayOfWeekName, IsWeekend
    )
    VALUES (
        CAST(CONVERT(VARCHAR(8), @StartDate, 112) AS INT),
        @StartDate,
        YEAR(@StartDate),
        DATEPART(QUARTER, @StartDate),
        MONTH(@StartDate),
        DATENAME(MONTH, @StartDate),
        DAY(@StartDate),
        DATENAME(WEEKDAY, @StartDate),
        CASE WHEN DATENAME(WEEKDAY, @StartDate) IN ('Saturday', 'Sunday') THEN 1 ELSE 0 END
    );

    SET @StartDate = DATEADD(DAY, 1, @StartDate);
END;

INSERT INTO gold.Dim_Date (
    DateKey, FullDate, CalendarYear, CalendarQuarter,
    CalendarMonth, MonthName, DayOfMonth, DayOfWeekName, IsWeekend
)
VALUES (-1, '1900-01-01', 1900, 1, 1, 'Unknown', 1, 'Unknown', 0);
GO

-- 7. Populate Fact_ExchangeRates
INSERT INTO gold.Fact_ExchangeRates (Date, Currency, RateToDate)
SELECT 
    Date,
    Currency,
    COALESCE(
        RateToUSD,
        LAG(RateToUSD) OVER (PARTITION BY Currency ORDER BY Date ASC),
        MAX(RateToUSD) OVER (PARTITION BY Currency)
    )
FROM silver.exchange_rates
WHERE Date IS NOT NULL;
GO

-- 8. Populate Fact_Sales
WITH CombinedOrders AS (
    SELECT OrderID, CustomerID, OrderDate, OrderTypeID FROM silver.ORDERS_2025
    UNION ALL
    SELECT OrderID, CustomerID, OrderDate, OrderTypeID FROM silver.ORDERS_2026
),
PaymentPreAgg AS (
    SELECT 
        si.OrderID,
        MIN(sp.PaymentID) AS PaymentID,
        MIN(sp.PaymentDate) AS PaymentDate
    FROM silver.INVOICES AS si
    INNER JOIN silver.payments AS sp 
        ON si.InvoiceID = sp.InvoiceID
    GROUP BY si.OrderID
),
DateCorrection AS (
    SELECT
        fs.OrderID,
        fa.LineItemID,
        COALESCE(dc.CustomerKey, -1) AS CustomerKey,
        COALESCE(dp.ProductKey, -1) AS ProductKey,
        COALESCE(dof.OrderFlagKey, -1) AS OrderFlagKey,
        COALESCE(
            dd.DateKey,
            CASE 
                WHEN fs.OrderDate IS NOT NULL AND fs.OrderDate <> '1900-01-01' 
                THEN CAST(CONVERT(VARCHAR(8), fs.OrderDate, 112) AS INT)
                ELSE -1 
            END,
            -1
        ) AS DateKey,
        COALESCE(dcp.CampaignKey, -1) AS CampaignKey,
        COALESCE(si.InvoiceID, 'Unknown') AS InvoiceID,
        COALESCE(il.InvoiceLineID, -1) AS InvoiceLineID,
        COALESCE(ss.ShipmentID, 'Unknown') AS ShipmentID,
        COALESCE(pfp.PaymentID, 'Unknown') AS PaymentID,
        CASE 
            WHEN YEAR(CAST(COALESCE(fs.OrderDate, si.InvoiceDate) AS DATE)) < 2024 
            THEN CAST(NULLIF(COALESCE(si.InvoiceDate, fs.OrderDate), '1900-01-01') AS DATE)
            ELSE CAST(COALESCE(fs.OrderDate, si.InvoiceDate) AS DATE)
        END AS OrderDate,
        CASE 
            WHEN YEAR(CAST(COALESCE(si.InvoiceDate, fs.OrderDate) AS DATE)) < 2024 THEN NULL
            ELSE CAST(COALESCE(si.InvoiceDate, fs.OrderDate) AS DATE) 
        END AS InvoiceDate,
        CAST(
            CASE
                WHEN ss.ShipDate > DATEADD(DAY, 7, COALESCE(fs.OrderDate, si.InvoiceDate))
                  OR ss.ShipDate IS NULL 
                  OR ss.ShipDate < COALESCE(fs.OrderDate, si.InvoiceDate) 
                  OR ss.ShipDate = '1900-01-01'
                THEN DATEADD(DAY, 7, COALESCE(fs.OrderDate, si.InvoiceDate))
                ELSE ss.ShipDate
            END AS DATE
        ) AS ShipDate,
        CAST(
            CASE 
                WHEN pfp.PaymentDate > DATEADD(DAY, 10, COALESCE(fs.OrderDate, si.InvoiceDate))
                  OR pfp.PaymentDate IS NULL 
                  OR pfp.PaymentDate < COALESCE(fs.OrderDate, si.InvoiceDate) 
                THEN DATEADD(DAY, 10, COALESCE(fs.OrderDate, si.InvoiceDate))
                ELSE pfp.PaymentDate
            END AS DATE
        ) AS PaymentDate,
        fs.OrderTypeID,
        COALESCE(
            fa.Quantity,
            il.BilledQuantity,
            CASE 
                WHEN il.LineTotal IS NOT NULL AND fa.UnitPrice IS NOT NULL AND fa.UnitPrice > 0 
                THEN CAST(ROUND(il.LineTotal / fa.UnitPrice, 0) AS INT)
                ELSE NULL 
            END,
            0
        ) AS Quantity,
        COALESCE(il.BilledQuantity, fa.Quantity, 0) AS BilledQuantity,
        COALESCE(fa.UnitPrice, dp.BasePrice, 0.00) AS UnitPrice,
        ISNULL(fa.DiscountAmount, 0.00) AS DiscountAmount,
        ISNULL(si.TaxAmount, 0.00) AS TaxAmount,
        il.LineTotal AS RawLineTotal
    FROM CombinedOrders AS fs
    INNER JOIN silver.order_line_items AS fa 
        ON fs.OrderID = fa.OrderID
    LEFT JOIN silver.INVOICES AS si 
        ON fs.OrderID = si.OrderID
    LEFT JOIN silver.INVOICE_LINES AS il 
        ON si.InvoiceID = il.InvoiceID 
       AND fa.LineItemID = il.InvoiceLineID
    LEFT JOIN silver.shipments AS ss 
        ON fs.OrderID = ss.OrderID
    LEFT JOIN PaymentPreAgg AS pfp 
        ON fs.OrderID = pfp.OrderID
    LEFT JOIN gold.Dim_Customers AS dc 
        ON dc.CustomerID = fs.CustomerID
    LEFT JOIN gold.Dim_Products AS dp 
        ON dp.ProductID = fa.ProductKey
    LEFT JOIN gold.Dim_Date AS dd 
        ON dd.FullDate = CAST(fs.OrderDate AS DATE)
    LEFT JOIN gold.Dim_Campaign AS dcp 
        ON DATETRUNC(MONTH, dcp.StartDate) = DATETRUNC(MONTH, dd.FullDate)
    LEFT JOIN gold.Dim_Order_Flags AS dof
        ON fs.OrderID = dof.OrderID
)
INSERT INTO gold.Fact_Sales (
    OrderID, CustomerKey, LineItemID, ProductKey, DateKey,
    CampaignKey, OrderFlagKey, InvoiceID, InvoiceLineID, ShipmentID,
    PaymentID, OrderTypeID, OrderDate, InvoiceDate, ShipDate,
    PaymentDate, Quantity, BilledQuantity, UnitPrice, DiscountAmount,
    TaxAmount, GrossRevenue, NetRevenue, LineTotal
)
SELECT 
    OrderID,
    CustomerKey,
    LineItemID,
    ProductKey,
    DateKey,
    CampaignKey,
    OrderFlagKey,
    InvoiceID,
    InvoiceLineID,
    ShipmentID,
    PaymentID,
    OrderTypeID,
    OrderDate,
    InvoiceDate,
    CASE WHEN YEAR(ShipDate) < 2024 THEN NULL ELSE ShipDate END,
    CASE WHEN YEAR(PaymentDate) < 2024 THEN NULL ELSE PaymentDate END,
    Quantity,
    BilledQuantity,
    UnitPrice,
    DiscountAmount,
    TaxAmount,
    CASE WHEN COALESCE(Quantity, 0) = 0 OR COALESCE(UnitPrice, 0) = 0 THEN 0.00 ELSE (Quantity * UnitPrice) END,
    CASE WHEN COALESCE(Quantity, 0) = 0 OR COALESCE(UnitPrice, 0) = 0 THEN 0.00 ELSE (Quantity * UnitPrice) - DiscountAmount END,
    COALESCE(RawLineTotal, ((Quantity * UnitPrice) - DiscountAmount + TaxAmount), 0.00)
FROM DateCorrection;
GO