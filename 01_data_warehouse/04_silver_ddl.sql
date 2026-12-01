/* ============================================================================
   SCRIPT:  04_silver_ddl.sql
   PURPOSE: Create typed, standardized Silver tables and silver.error_log
============================================================================ */

USE sls;
GO

DROP TABLE IF EXISTS silver.Address;
DROP TABLE IF EXISTS silver.CAMPAIGN_LOG;
DROP TABLE IF EXISTS silver.campaign_skus;
DROP TABLE IF EXISTS silver.cities;
DROP TABLE IF EXISTS silver.customer_contacts;
DROP TABLE IF EXISTS silver.CUST_MASTER;
DROP TABLE IF EXISTS silver.dim_order;
DROP TABLE IF EXISTS silver.exchange_rates;
DROP TABLE IF EXISTS silver.inventory;
DROP TABLE IF EXISTS silver.INVOICES;
DROP TABLE IF EXISTS silver.INVOICE_LINES;
DROP TABLE IF EXISTS silver.ORDERS_2025;
DROP TABLE IF EXISTS silver.ORDERS_2026;
DROP TABLE IF EXISTS silver.order_line_items;
DROP TABLE IF EXISTS silver.payments;
DROP TABLE IF EXISTS silver.products;
DROP TABLE IF EXISTS silver.regions;
DROP TABLE IF EXISTS silver.sales_targets;
DROP TABLE IF EXISTS silver.security;
DROP TABLE IF EXISTS silver.shipments;
DROP TABLE IF EXISTS silver.subcategories;
DROP TABLE IF EXISTS silver.user_details;
DROP TABLE IF EXISTS silver.error_log;
GO

CREATE TABLE silver.Address (
    AddressID       INT NOT NULL,
    Street          VARCHAR(100),
    CityID          VARCHAR(50),
    ZipCode         VARCHAR(10)
);

CREATE TABLE silver.CAMPAIGN_LOG (
    CampaignID      VARCHAR(20) NOT NULL,
    CampaignName    VARCHAR(50),
    StartDate       DATE,
    EndDate         DATE
);

CREATE TABLE silver.campaign_skus (
    CampaignID      VARCHAR(25) NOT NULL,
    ProductKey      VARCHAR(25) NOT NULL
);

CREATE TABLE silver.cities (
    CityID          VARCHAR(50) NOT NULL,
    CityName        VARCHAR(50),
    RegionID        VARCHAR(20) NOT NULL
);

CREATE TABLE silver.customer_contacts (
    CustomerID      VARCHAR(50) NOT NULL,
    Email           VARCHAR(255),
    Phone           VARCHAR(50),
    IsPrimary       INT
);

CREATE TABLE silver.CUST_MASTER (
    CustomerID      VARCHAR(50) NOT NULL,
    FirstName       VARCHAR(50),
    LastName        VARCHAR(50),
    DOB             DATE,
    AddressID       INT
);

CREATE TABLE silver.dim_order (
    OrderTypeID     INT NOT NULL,
    OrderChannel    VARCHAR(50)
);

CREATE TABLE silver.exchange_rates (
    Date            DATE,
    Currency        CHAR(3),
    RateToUSD       DECIMAL(10, 2)
);

CREATE TABLE silver.inventory (
    ProductKey      VARCHAR(50) NOT NULL,
    WarehouseID     VARCHAR(20) NOT NULL,
    StockQuantity   INT
);

CREATE TABLE silver.INVOICES (
    InvoiceID       VARCHAR(50) NOT NULL,
    OrderID         VARCHAR(50) NOT NULL,
    InvoiceDate     DATETIME,
    TaxAmount       DECIMAL(10, 2)
);

CREATE TABLE silver.INVOICE_LINES (
    InvoiceLineID   INT NOT NULL,
    InvoiceID       VARCHAR(50) NOT NULL,
    ProductKey      VARCHAR(50) NOT NULL,
    BilledQuantity  INT,
    LineTotal       DECIMAL(10, 2)
);

CREATE TABLE silver.ORDERS_2025 (
    OrderID         VARCHAR(50) NOT NULL,
    CustomerID      VARCHAR(50) NOT NULL,
    OrderDate       DATETIME,
    OrderTypeID     INT NOT NULL,
    Status          VARCHAR(50)
);

CREATE TABLE silver.ORDERS_2026 (
    OrderID         VARCHAR(50) NOT NULL,
    CustomerID      VARCHAR(50) NOT NULL,
    OrderDate       DATE,
    OrderTypeID     INT NOT NULL,
    Status          VARCHAR(50)
);

CREATE TABLE silver.order_line_items (
    LineItemID      INT NOT NULL,
    OrderID         VARCHAR(50) NOT NULL,
    ProductKey      VARCHAR(50) NOT NULL,
    Quantity        INT,
    UnitPrice       DECIMAL(10, 2),
    DiscountAmount  DECIMAL(10, 2)
);

CREATE TABLE silver.payments (
    PaymentID       VARCHAR(50) NOT NULL,
    InvoiceID       VARCHAR(50) NOT NULL,
    AmountPaid      DECIMAL(10, 2),
    PaymentMethod   VARCHAR(50),
    PaymentDate     DATE
);

CREATE TABLE silver.products (
    ProductKey      VARCHAR(50) NOT NULL,
    ProductName     VARCHAR(100),
    SubcatID        VARCHAR(50) NOT NULL,
    BasePrice       DECIMAL(10, 2)
);

CREATE TABLE silver.regions (
    RegionID        VARCHAR(20) NOT NULL,
    RegionName      VARCHAR(50)
);

CREATE TABLE silver.sales_targets (
    RegionID        VARCHAR(20) NOT NULL,
    TargetMonth     DATE,
    TargetRevenue   DECIMAL(10, 2)
);

CREATE TABLE silver.security (
    UserID          VARCHAR(20) NOT NULL,
    Role            VARCHAR(50),
    RegionAccess    VARCHAR(20)
);

CREATE TABLE silver.shipments (
    ShipmentID      VARCHAR(50) NOT NULL,
    OrderID         VARCHAR(50) NOT NULL,
    ShipDate        DATETIME,
    Carrier         VARCHAR(20),
    TrackingCode    VARCHAR(50)
);

CREATE TABLE silver.subcategories (
    SubcatID        VARCHAR(20) NOT NULL,
    SubCategoryName VARCHAR(50),
    ParentCategory  VARCHAR(50)
);

CREATE TABLE silver.user_details (
    UserID          VARCHAR(20) NOT NULL,
    Username        VARCHAR(25),
    EmployeeID      VARCHAR(50) NOT NULL
);

CREATE TABLE silver.error_log (
    ErrorLogID      INT IDENTITY(1, 1) PRIMARY KEY,
    TableName       VARCHAR(50) NOT NULL,
    ErrorReason     VARCHAR(255),
    RawDataKey      VARCHAR(100),
    ErrorDetails    VARCHAR(MAX),
    LoggedAt        DATETIME DEFAULT GETDATE()
);
GO