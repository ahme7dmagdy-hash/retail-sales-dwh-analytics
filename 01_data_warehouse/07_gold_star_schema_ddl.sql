/* ============================================================================
   SCRIPT:  07_gold_star_schema_ddl.sql
   PURPOSE: Create Partition Function/Scheme, Gold Star Schema Dimensions & Facts
            (including Targets, Inventory, & RLS Security), FKs, and Indexes
============================================================================ */

USE sls;
GO

-- 1. Drop Fact Tables First (Respecting Foreign Key Dependencies)
DROP TABLE IF EXISTS gold.Fact_Sales;
DROP TABLE IF EXISTS gold.Fact_ExchangeRates;
DROP TABLE IF EXISTS gold.Fact_Targets;
DROP TABLE IF EXISTS gold.Fact_Inventory;

-- 2. Drop Dimension & Security Tables
DROP TABLE IF EXISTS gold.Dim_Security;
DROP TABLE IF EXISTS gold.Dim_Customers;
DROP TABLE IF EXISTS gold.Dim_Campaign;
DROP TABLE IF EXISTS gold.Dim_Products;
DROP TABLE IF EXISTS gold.Dim_Order_Flags;
DROP TABLE IF EXISTS gold.Dim_Date;
GO

-- 3. Drop & Recreate Partition Scheme and Partition Function for Fact_Sales
IF EXISTS (SELECT * FROM sys.partition_schemes WHERE name = 'ps_SalesDateKey')
    DROP PARTITION SCHEME ps_SalesDateKey;
IF EXISTS (SELECT * FROM sys.partition_functions WHERE name = 'pf_SalesDateKey')
    DROP PARTITION FUNCTION pf_SalesDateKey;
GO

CREATE PARTITION FUNCTION pf_SalesDateKey (INT)
AS RANGE RIGHT FOR VALUES (
    20240101,  -- Partition 1: Dummy (-1) & Pre-2024 historical
    20250101,  -- Partition 2: Full Year 2024 (20240101 - 20241231)
    20260101,  -- Partition 3: Full Year 2025 (20250101 - 20251231)
    20270101   -- Partition 4: Full Year 2026 (20260101 - 20261231) | Partition 5: 2027+
);
GO

CREATE PARTITION SCHEME ps_SalesDateKey
AS PARTITION pf_SalesDateKey
ALL TO ([PRIMARY]);
GO

-- 4. Dimension Tables
CREATE TABLE gold.Dim_Customers (
    CustomerKey         INT IDENTITY(1, 1) PRIMARY KEY,
    CustomerID          VARCHAR(50) UNIQUE NOT NULL,
    FirstName           VARCHAR(100) NOT NULL,
    LastName            VARCHAR(100) NOT NULL,
    FullName            VARCHAR(200) NOT NULL,
    BirthDate           DATE NULL,
    Email               VARCHAR(255) NOT NULL,
    Phone               VARCHAR(100) NOT NULL,
    Region              VARCHAR(50) NOT NULL,
    City                VARCHAR(50) NOT NULL,
    Street              VARCHAR(100) NOT NULL,
    ZipCode             INT NOT NULL,
    EffectiveDate       DATETIME2 DEFAULT GETDATE() NOT NULL
);

CREATE TABLE gold.Dim_Campaign (
    CampaignKey         INT IDENTITY(1, 1) PRIMARY KEY,
    CampaignID          VARCHAR(50) UNIQUE NOT NULL,
    CampaignName        VARCHAR(100) NOT NULL,
    StartDate           DATE NOT NULL,
    EndDate             DATE NOT NULL,
    EffectiveDate       DATETIME2 DEFAULT GETDATE() NOT NULL
);

CREATE TABLE gold.Dim_Products (
    ProductKey          INT IDENTITY(1, 1) PRIMARY KEY,
    ProductID           VARCHAR(50) UNIQUE NOT NULL,
    ProductName         VARCHAR(100) NOT NULL,
    Category            VARCHAR(100) NOT NULL,
    SubCategory         VARCHAR(100) NOT NULL,
    BasePrice           DECIMAL(10, 2) NOT NULL
);

CREATE TABLE gold.Dim_Order_Flags (
    OrderFlagKey        INT IDENTITY(1, 1) PRIMARY KEY,
    OrderID             VARCHAR(50) UNIQUE NOT NULL,
    Channel             VARCHAR(50) NOT NULL,
    Status              VARCHAR(50) NOT NULL,
    Carrier             VARCHAR(50) NOT NULL,
    PayMethod           VARCHAR(50) NOT NULL
);

CREATE TABLE gold.Dim_Date (
    DateKey             INT PRIMARY KEY,
    FullDate            DATE NOT NULL,
    CalendarYear        INT NOT NULL,
    CalendarQuarter     INT NOT NULL,
    CalendarMonth       INT NOT NULL,
    MonthName           VARCHAR(15) NOT NULL,
    DayOfMonth          INT NOT NULL,
    DayOfWeekName       VARCHAR(15) NOT NULL,
    IsWeekend           BIT NOT NULL
);

-- Row-Level Security (RLS) Bridge Table for Power BI Governance
CREATE TABLE gold.Dim_Security (
    SecurityKey         INT IDENTITY(1, 1) PRIMARY KEY,
    UserID              VARCHAR(20) NOT NULL,
    Username            VARCHAR(50) NOT NULL,
    EmployeeID          VARCHAR(50) NOT NULL,
    Role                VARCHAR(50) NOT NULL,
    RegionID            VARCHAR(20) NOT NULL,
    RegionName          VARCHAR(50) NOT NULL
);

-- 5. Fact Tables
CREATE TABLE gold.Fact_ExchangeRates (
    ExchangeRateKey     INT IDENTITY(1, 1) PRIMARY KEY,
    Date                DATE NOT NULL,
    Currency            CHAR(3) NOT NULL,
    RateToDate          DECIMAL(10, 2) NOT NULL
);

CREATE TABLE gold.Fact_Targets (
    TargetKey           INT IDENTITY(1, 1) PRIMARY KEY,
    DateKey             INT NOT NULL,
    RegionID            VARCHAR(20) NOT NULL,
    RegionName          VARCHAR(50) NOT NULL,
    TargetMonth         DATE NOT NULL,
    TargetRevenue       DECIMAL(18, 2) NOT NULL,
    CONSTRAINT FK_FactTargets_Dates FOREIGN KEY (DateKey) REFERENCES gold.Dim_Date(DateKey)
);

CREATE TABLE gold.Fact_Inventory (
    InventoryKey        INT IDENTITY(1, 1) PRIMARY KEY,
    ProductKey          INT NOT NULL,
    WarehouseID         VARCHAR(20) NOT NULL,
    StockQuantity       INT NOT NULL,
    SnapshotDate        DATE DEFAULT CAST(GETDATE() AS DATE) NOT NULL,
    CONSTRAINT FK_FactInventory_Products FOREIGN KEY (ProductKey) REFERENCES gold.Dim_Products(ProductKey)
);

-- Partitioned Fact_Sales Table (Clustered on OrderKey + Partition Column DateKey)
CREATE TABLE gold.Fact_Sales (
    OrderKey            INT IDENTITY(1, 1) NOT NULL,
    OrderID             VARCHAR(50) NOT NULL,
    LineItemID          INT NOT NULL,
    InvoiceID           VARCHAR(50) NOT NULL,
    InvoiceLineID       INT NOT NULL,
    ShipmentID          VARCHAR(50) NOT NULL,
    PaymentID           VARCHAR(50) NOT NULL,
    OrderTypeID         INT NOT NULL,
    CustomerKey         INT NOT NULL,
    ProductKey          INT NOT NULL,
    DateKey             INT NOT NULL,
    CampaignKey         INT NOT NULL,
    OrderFlagKey        INT NOT NULL,
    OrderDate           DATE NULL,
    InvoiceDate         DATE NULL,
    ShipDate            DATE NULL,
    PaymentDate         DATE NULL,
    Quantity            INT NOT NULL,
    BilledQuantity      INT NOT NULL,
    UnitPrice           DECIMAL(10, 2) NOT NULL,
    DiscountAmount      DECIMAL(10, 2) NOT NULL,
    TaxAmount           DECIMAL(10, 2) NOT NULL,
    GrossRevenue        DECIMAL(10, 2) NOT NULL,
    NetRevenue          DECIMAL(10, 2) NOT NULL,
    LineTotal           DECIMAL(10, 2) NOT NULL,

    CONSTRAINT PK_FactSales           PRIMARY KEY CLUSTERED (OrderKey, DateKey) ON ps_SalesDateKey(DateKey),
    CONSTRAINT FK_FactSales_Customers FOREIGN KEY (CustomerKey)   REFERENCES gold.Dim_Customers(CustomerKey),
    CONSTRAINT FK_FactSales_Products  FOREIGN KEY (ProductKey)    REFERENCES gold.Dim_Products(ProductKey),
    CONSTRAINT FK_FactSales_Dates     FOREIGN KEY (DateKey)       REFERENCES gold.Dim_Date(DateKey),
    CONSTRAINT FK_FactSales_Campaigns FOREIGN KEY (CampaignKey)   REFERENCES gold.Dim_Campaign(CampaignKey),
    CONSTRAINT FK_FactSales_Flags     FOREIGN KEY (OrderFlagKey)  REFERENCES gold.Dim_Order_Flags(OrderFlagKey)
) ON ps_SalesDateKey(DateKey);
GO

-- 6. Partition-Aligned & Covering Nonclustered Indexes
CREATE NONCLUSTERED INDEX IX_FactSales_DateKey      ON gold.Fact_Sales (DateKey)      INCLUDE (NetRevenue, LineTotal, Quantity, OrderID) ON ps_SalesDateKey(DateKey);
CREATE NONCLUSTERED INDEX IX_FactSales_CustomerKey  ON gold.Fact_Sales (CustomerKey)  INCLUDE (NetRevenue, OrderDate, OrderID) ON ps_SalesDateKey(DateKey);
CREATE NONCLUSTERED INDEX IX_FactSales_ProductKey   ON gold.Fact_Sales (ProductKey)   INCLUDE (NetRevenue, Quantity, BilledQuantity, UnitPrice) ON ps_SalesDateKey(DateKey);
CREATE NONCLUSTERED INDEX IX_FactSales_OrderFlagKey ON gold.Fact_Sales (OrderFlagKey) INCLUDE (NetRevenue, Quantity, OrderDate, ShipDate) ON ps_SalesDateKey(DateKey);
CREATE NONCLUSTERED INDEX IX_FactSales_CampaignKey  ON gold.Fact_Sales (CampaignKey)  INCLUDE (NetRevenue, Quantity, DiscountAmount) ON ps_SalesDateKey(DateKey);

CREATE NONCLUSTERED INDEX IX_FactTargets_RegionDate ON gold.Fact_Targets (RegionName, DateKey) INCLUDE (TargetRevenue);
CREATE NONCLUSTERED INDEX IX_FactInventory_Product  ON gold.Fact_Inventory (ProductKey) INCLUDE (StockQuantity, WarehouseID);
CREATE NONCLUSTERED INDEX IX_ExchangeRates_DateCurr ON gold.Fact_ExchangeRates (Date, Currency) INCLUDE (RateToDate);
GO