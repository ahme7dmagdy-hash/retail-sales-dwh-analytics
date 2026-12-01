/* ============================================================================
   SCRIPT:  05_silver_load_procedure.sql
   PURPOSE: Create and execute stored procedure silver.usp_LoadSilverLayer
            to cleanse, deduplicate, type-cast, and audit Bronze -> Silver
============================================================================ */

USE sls;
GO

CREATE OR ALTER PROCEDURE silver.usp_LoadSilverLayer AS
BEGIN
    SET NOCOUNT ON;

    BEGIN TRY
        PRINT '------------------------------------------------';
        PRINT '>> Truncating Silver Layer Tables';
        PRINT '------------------------------------------------';

        TRUNCATE TABLE silver.Address;
        TRUNCATE TABLE silver.CAMPAIGN_LOG;
        TRUNCATE TABLE silver.cities;
        TRUNCATE TABLE silver.campaign_skus;
        TRUNCATE TABLE silver.CUST_MASTER;
        TRUNCATE TABLE silver.customer_contacts;
        TRUNCATE TABLE silver.dim_order;
        TRUNCATE TABLE silver.exchange_rates;
        TRUNCATE TABLE silver.inventory;
        TRUNCATE TABLE silver.INVOICE_LINES;
        TRUNCATE TABLE silver.INVOICES;
        TRUNCATE TABLE silver.order_line_items;
        TRUNCATE TABLE silver.ORDERS_2025;
        TRUNCATE TABLE silver.ORDERS_2026;
        TRUNCATE TABLE silver.payments;
        TRUNCATE TABLE silver.products;
        TRUNCATE TABLE silver.regions;
        TRUNCATE TABLE silver.sales_targets;
        TRUNCATE TABLE silver.security;
        TRUNCATE TABLE silver.shipments;
        TRUNCATE TABLE silver.subcategories;
        TRUNCATE TABLE silver.user_details;
        TRUNCATE TABLE silver.error_log;

        PRINT '>> Truncating Silver Layer Completed Successfully';
        PRINT '------------------------------------------------';
        PRINT '>> Loading Cleansed Data into Silver Layer';
        PRINT '------------------------------------------------';

        -- 1. Address
        INSERT INTO silver.Address (AddressID, Street, CityID, ZipCode)
        SELECT 
            CAST(AddressID AS INT),
            CASE 
                WHEN silver.InitCap(TRIM(Street)) IN ('', '-', 'N/A', 'Nan', 'Null') THEN NULL
                ELSE silver.InitCap(TRIM(Street))
            END,
            TRIM(CityID),
            NULLIF(TRY_CAST(NULLIF(TRIM(ZipCode), 'N/A') AS INT), 0)
        FROM bronze.Address;

        -- 2. Campaign Log (with date parsing & missing start/end imputation)
        INSERT INTO silver.CAMPAIGN_LOG (CampaignID, CampaignName, StartDate, EndDate)
        SELECT 
            CampaignID,
            CASE
                WHEN silver.InitCap(TRIM(CampaignName)) IN ('N/A', 'Nan') THEN NULL
                ELSE silver.InitCap(TRIM(CampaignName))
            END,
            CASE 
                WHEN COALESCE(TRY_CAST(StartDate AS DATE), TRY_CONVERT(DATE, StartDate, 103)) IS NULL 
                    THEN DATEADD(MONTH, 1, LAG(TRY_CAST(StartDate AS DATE)) OVER (ORDER BY CampaignID))
                WHEN YEAR(COALESCE(TRY_CAST(StartDate AS DATE), TRY_CONVERT(DATE, StartDate, 103))) < 2024 
                    THEN DATEADD(MONTH, -1, COALESCE(TRY_CAST(EndDate AS DATE), TRY_CONVERT(DATE, EndDate, 103)))
                ELSE COALESCE(TRY_CAST(StartDate AS DATE), TRY_CONVERT(DATE, StartDate, 103))
            END,
            CASE
                WHEN COALESCE(TRY_CAST(EndDate AS DATE), TRY_CONVERT(DATE, EndDate, 103)) IS NULL 
                     OR YEAR(COALESCE(TRY_CAST(EndDate AS DATE), TRY_CONVERT(DATE, EndDate, 103))) < 2024 
                    THEN DATEADD(MONTH, 1, COALESCE(TRY_CAST(StartDate AS DATE), TRY_CONVERT(DATE, StartDate, 103)))
                ELSE COALESCE(TRY_CAST(EndDate AS DATE), TRY_CONVERT(DATE, EndDate, 103))
            END
        FROM bronze.CAMPAIGN_LOG;

        -- 3. Campaign SKUs
        INSERT INTO silver.campaign_skus (CampaignID, ProductKey)
        SELECT CampaignID, ProductKey
        FROM bronze.campaign_skus;

        -- 4. Cities (Deduplication + known missing city repair)
        WITH DedupCities AS (
            SELECT 
                CityID,
                CASE
                    WHEN silver.InitCap(TRIM(CityName)) IS NULL AND CityID = 'CTY-1' THEN 'New York'
                    WHEN silver.InitCap(TRIM(CityName)) = 'Nan' AND CityID = 'CTY-7' THEN 'Paris'
                    ELSE silver.InitCap(TRIM(CityName))
                END AS CityName,
                RegionID,
                ROW_NUMBER() OVER (PARTITION BY CityID ORDER BY CityID) AS rn
            FROM bronze.cities
        )
        INSERT INTO silver.cities (CityID, CityName, RegionID)
        SELECT CityID, CityName, RegionID
        FROM DedupCities
        WHERE rn = 1;

        -- 5. Customer Master
        WITH CleanCustomers AS (
            SELECT
                CustomerID,
                UPPER(LEFT(TRIM(FirstName), 1)) + LOWER(SUBSTRING(TRIM(FirstName), 2, LEN(TRIM(FirstName)))) AS FirstName,
                UPPER(LEFT(TRIM(LastName), 1)) + LOWER(SUBSTRING(TRIM(LastName), 2, LEN(TRIM(LastName)))) AS LastName,
                COALESCE(TRY_CAST(DOB AS DATE), TRY_CONVERT(DATE, DOB, 103)) AS DOB,
                TRY_CAST(AddressID AS INT) AS AddressID
            FROM bronze.CUST_MASTER
        )
        INSERT INTO silver.CUST_MASTER (CustomerID, FirstName, LastName, DOB, AddressID)
        SELECT
            CustomerID,
            CASE WHEN FirstName IN ('Null', '', '-') THEN NULL ELSE FirstName END,
            CASE WHEN LastName IN ('Null', '', '-') THEN NULL ELSE LastName END,
            DOB,
            AddressID
        FROM CleanCustomers;

        -- 6. Customer Contacts
        INSERT INTO silver.customer_contacts (CustomerID, Email, Phone, IsPrimary)
        SELECT 
            CustomerID,
            CASE WHEN LOWER(TRIM(Email)) IN ('', '-', 'n/a', 'nan', 'null') THEN NULL ELSE LOWER(TRIM(Email)) END,
            CASE WHEN TRIM(Phone) IN ('', '-', 'N/A', 'NaN', 'NULL') THEN NULL ELSE TRIM(Phone) END,
            IsPrimary
        FROM bronze.customer_contacts;

        -- 7. Dim Order (Deduplicated)
        WITH DedupOrderTypes AS (
            SELECT 
                TRY_CAST(OrderTypeID AS INT) AS OrderTypeID,
                silver.InitCap(TRIM(OrderChannel)) AS OrderChannel,
                ROW_NUMBER() OVER (PARTITION BY OrderTypeID ORDER BY OrderTypeID) AS rn
            FROM bronze.dim_order
        )
        INSERT INTO silver.dim_order (OrderTypeID, OrderChannel)
        SELECT OrderTypeID, OrderChannel
        FROM DedupOrderTypes
        WHERE rn = 1;

        -- 8. Exchange Rates (Negative fix, sentinel cleanup, and LAG forward-fill)
        WITH CleanedRates AS (
            SELECT 
                COALESCE(TRY_CAST(Date AS DATE), TRY_CONVERT(DATE, Date, 103), '1900-01-01') AS CleanDate,
                UPPER(TRIM(Currency)) AS Currency,
                CASE
                    WHEN TRY_CAST(RateToUSD AS DECIMAL(10, 2)) < 0 THEN ABS(TRY_CAST(RateToUSD AS DECIMAL(10, 2)))
                    WHEN TRY_CAST(RateToUSD AS DECIMAL(10, 2)) >= 9999999.00 THEN NULL
                    ELSE TRY_CAST(RateToUSD AS DECIMAL(10, 2))
                END AS CleanedRate
            FROM bronze.exchange_rates
        )
        INSERT INTO silver.exchange_rates (Date, Currency, RateToUSD)
        SELECT 
            CleanDate,
            Currency,
            COALESCE(CleanedRate, LAG(CleanedRate) OVER (PARTITION BY Currency ORDER BY CleanDate ASC))
        FROM CleanedRates;

        -- 9. Inventory
        INSERT INTO silver.inventory (ProductKey, WarehouseID, StockQuantity)
        SELECT 
            ProductKey,
            UPPER(TRIM(WarehouseID)),
            CASE WHEN ABS(TRY_CAST(StockQuantity AS INT)) > 10000 THEN NULL ELSE ABS(TRY_CAST(StockQuantity AS INT)) END
        FROM bronze.inventory
        WHERE TRIM(WarehouseID) IS NOT NULL;

        -- 10. Invoice Lines
        INSERT INTO silver.INVOICE_LINES (InvoiceLineID, InvoiceID, ProductKey, BilledQuantity, LineTotal)
        SELECT
            TRY_CAST(InvoiceLineID AS INT),
            InvoiceID,
            ProductKey,
            CASE WHEN ABS(TRY_CAST(BilledQuantity AS INT)) > 100 THEN NULL ELSE ABS(TRY_CAST(BilledQuantity AS INT)) END,
            CASE WHEN TRY_CAST(LineTotal AS DECIMAL(10, 2)) > 50000.00 THEN NULL ELSE TRY_CAST(LineTotal AS DECIMAL(10, 2)) END
        FROM bronze.INVOICE_LINES;

        -- 11. Invoices
        INSERT INTO silver.INVOICES (InvoiceID, OrderID, InvoiceDate, TaxAmount)
        SELECT 
            InvoiceID,
            OrderID,
            COALESCE(TRY_CAST(InvoiceDate AS DATETIME), TRY_CONVERT(DATETIME, InvoiceDate, 103)),
            NULLIF(ABS(TRY_CAST(TaxAmount AS DECIMAL(10, 2))), 99999999.00)
        FROM bronze.INVOICES;

        -- 12. Order Line Items
        INSERT INTO silver.order_line_items (LineItemID, OrderID, ProductKey, Quantity, UnitPrice, DiscountAmount)
        SELECT 
            CAST(LineItemID AS INT),
            OrderID,
            ProductKey,
            NULLIF(ABS(TRY_CAST(Quantity AS INT)), 99999999),
            NULLIF(ABS(TRY_CAST(UnitPrice AS DECIMAL(10, 2))), 99999999.00),
            NULLIF(ABS(TRY_CAST(DiscountAmount AS DECIMAL(10, 2))), 99999999.00)
        FROM bronze.order_line_items;

        -- 13. Orders 2025
        INSERT INTO silver.ORDERS_2025 (OrderID, CustomerID, OrderDate, OrderTypeID, Status)
        SELECT
            OrderID,
            CustomerID,
            COALESCE(TRY_CAST(OrderDate AS DATETIME), TRY_CONVERT(DATETIME, OrderDate, 103)),
            CASE WHEN TRY_CAST(OrderTypeID AS INT) = 99 THEN -1 ELSE TRY_CAST(OrderTypeID AS INT) END,
            CASE 
                WHEN TRIM(Status) IN ('', '-') OR Status IS NULL THEN NULL
                ELSE UPPER(LEFT(TRIM(Status), 1)) + LOWER(SUBSTRING(TRIM(Status), 2, LEN(TRIM(Status))))
            END
        FROM bronze.ORDERS_2025;

        -- 14. Orders 2026
        INSERT INTO silver.ORDERS_2026 (OrderID, CustomerID, OrderDate, OrderTypeID, Status)
        SELECT
            OrderID,
            CustomerID,
            COALESCE(TRY_CAST(OrderDate AS DATE), TRY_CONVERT(DATE, OrderDate, 103)),
            CASE WHEN TRY_CAST(OrderTypeID AS INT) = 99 THEN -1 ELSE TRY_CAST(OrderTypeID AS INT) END,
            CASE 
                WHEN TRIM(Status) IN ('', '-') OR Status IS NULL THEN NULL
                ELSE UPPER(LEFT(TRIM(Status), 1)) + LOWER(SUBSTRING(TRIM(Status), 2, LEN(TRIM(Status))))
            END
        FROM bronze.ORDERS_2026;

        -- 15. Payments
        INSERT INTO silver.payments (PaymentID, InvoiceID, AmountPaid, PaymentMethod, PaymentDate)
        SELECT 
            PaymentID,
            InvoiceID,
            CASE 
                WHEN AmountPaid IN ('TBD', 'OOS', 'Error', 'Check') OR AmountPaid IS NULL 
                     OR ABS(TRY_CAST(AmountPaid AS DECIMAL(10, 2))) = 99999999.00 THEN NULL
                ELSE ABS(TRY_CAST(AmountPaid AS DECIMAL(10, 2)))
            END,
            CASE WHEN silver.InitCap(TRIM(PaymentMethod)) IN ('-', '') THEN NULL ELSE silver.InitCap(TRIM(PaymentMethod)) END,
            COALESCE(TRY_CAST(PaymentDate AS DATE), TRY_CONVERT(DATE, PaymentDate, 103))
        FROM bronze.payments;

        -- 16. Products (Deduplicated + currency symbol stripping)
        WITH DedupProducts AS (
            SELECT 
                ProductKey,
                CASE 
                    WHEN silver.InitCap(TRIM(ProductName)) IN ('', '-', 'N/A', 'Null') THEN NULL
                    ELSE silver.InitCap(TRIM(ProductName))
                END AS ProductName,
                SubcatID,
                ABS(TRY_CAST(REPLACE(REPLACE(BasePrice, '$', ''), ' USD', '') AS DECIMAL(10, 2))) AS BasePrice,
                ROW_NUMBER() OVER (PARTITION BY ProductKey ORDER BY ProductKey) AS rn
            FROM bronze.products
        )
        INSERT INTO silver.products (ProductKey, ProductName, SubcatID, BasePrice)
        SELECT ProductKey, ProductName, SubcatID, BasePrice
        FROM DedupProducts
        WHERE rn = 1;

        -- 17. Regions (Deduplicated)
        WITH CleanRegions AS (
            SELECT 
                UPPER(TRIM(RegionID)) AS RegionID,
                silver.InitCap(TRIM(RegionName)) AS RegionName,
                ROW_NUMBER() OVER (PARTITION BY UPPER(TRIM(RegionID)) ORDER BY UPPER(TRIM(RegionID))) AS rn
            FROM bronze.regions
        )
        INSERT INTO silver.regions (RegionID, RegionName)
        SELECT RegionID, RegionName
        FROM CleanRegions
        WHERE rn = 1;

        -- 18. Sales Targets
        INSERT INTO silver.sales_targets (RegionID, TargetMonth, TargetRevenue)
        SELECT
            UPPER(TRIM(RegionID)),
            COALESCE(TRY_CAST(TargetMonth AS DATE), TRY_CONVERT(DATE, TargetMonth, 103), '2025-09-30'),
            TRY_CAST(TargetRevenue AS DECIMAL(10, 2))
        FROM bronze.sales_targets;

        -- 19. Security
        INSERT INTO silver.security (UserID, Role, RegionAccess)
        SELECT 
            UserID,
            NULLIF(UPPER(LEFT(TRIM(Role), 1)) + LOWER(SUBSTRING(TRIM(Role), 2, LEN(TRIM(Role)))), 'N/a'),
            UPPER(TRIM(RegionAccess))
        FROM bronze.security;

        -- 20. Shipments
        INSERT INTO silver.shipments (ShipmentID, OrderID, ShipDate, Carrier, TrackingCode)
        SELECT 
            ShipmentID,
            OrderID,
            COALESCE(TRY_CAST(ShipDate AS DATETIME), TRY_CONVERT(DATETIME, ShipDate, 103)),
            CASE 
                WHEN TRIM(Carrier) IN ('-', '') THEN NULL 
                WHEN LOWER(TRIM(Carrier)) = 'fedex' THEN 'FedEx' 
                ELSE UPPER(TRIM(Carrier))
            END,
            CASE WHEN UPPER(TRIM(TrackingCode)) IN ('-', '') THEN NULL ELSE UPPER(TRIM(TrackingCode)) END
        FROM bronze.shipments;

        -- 21. Subcategories
        INSERT INTO silver.subcategories (SubcatID, SubCategoryName, ParentCategory)
        SELECT 
            SubcatID,
            CASE WHEN LOWER(TRIM(SubCategoryName)) = 'tvs' THEN 'TVs' ELSE silver.InitCap(TRIM(SubCategoryName)) END,
            silver.InitCap(TRIM(ParentCategory))
        FROM bronze.subcategories
        WHERE SubcatID <> 'SubcatID';

        -- 22. User Details
        INSERT INTO silver.user_details (UserID, Username, EmployeeID)
        SELECT 
            UserID,
            CASE WHEN LOWER(TRIM(Username)) IN ('nan', 'null') THEN NULL ELSE LOWER(TRIM(Username)) END,
            EmployeeID
        FROM bronze.user_details;

        PRINT '>> Loading Silver Layer Completed Successfully';
        PRINT '------------------------------------------------';
        PRINT '>> Populating silver.error_log Audit Table';
        PRINT '------------------------------------------------';

        INSERT INTO silver.error_log (TableName, ErrorReason, RawDataKey, ErrorDetails)
        SELECT 
            'user_details',
            'Unknown Username',
            UserID,
            CONCAT('UserID: ', UserID, ' | Username: ', LOWER(TRIM(Username)))
        FROM bronze.user_details
        WHERE LOWER(TRIM(Username)) IN ('nan', 'null');

        INSERT INTO silver.error_log (TableName, ErrorReason, RawDataKey, ErrorDetails)
        SELECT 
            'inventory',
            'Invalid Values In WarehouseID Column',
            ProductKey,
            CONCAT('ProductKey: ', ProductKey, ' | WarehouseID: ', ISNULL(WarehouseID, 'NULL'))
        FROM bronze.inventory
        WHERE WarehouseID IS NULL OR UPPER(TRIM(WarehouseID)) IN ('', '-', 'N/A', 'NAN', 'NULL');

        INSERT INTO silver.error_log (TableName, ErrorReason, RawDataKey, ErrorDetails)
        SELECT 
            'ORDERS_2025',
            'Invalid OrderTypeID (99 Mapped to -1)',
            OrderID,
            CONCAT('OrderID: ', OrderID, ' | OrderTypeID: ', OrderTypeID)
        FROM bronze.ORDERS_2025
        WHERE TRY_CAST(OrderTypeID AS INT) = 99;

        PRINT '>> Audit Complete. Inspect silver.vw_DailyDataQualityAlert for summary.';
    END TRY
    BEGIN CATCH
        PRINT 'ErrorMessage: ' + ERROR_MESSAGE();
        PRINT 'ErrorLine: ' + CAST(ERROR_LINE() AS NVARCHAR);
        PRINT 'ErrorNumber: ' + CAST(ERROR_NUMBER() AS NVARCHAR);
    END CATCH
END;
GO

EXEC silver.usp_LoadSilverLayer;
GO