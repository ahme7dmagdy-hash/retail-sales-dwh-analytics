/* ============================================================================
   SCRIPT:  02_bronze_ddl.sql
   PURPOSE: Drop and recreate all 22 raw Bronze landing tables (schema-on-read)
============================================================================ */

USE sls;
GO

DROP TABLE IF EXISTS bronze.Address;
DROP TABLE IF EXISTS bronze.CAMPAIGN_LOG;
DROP TABLE IF EXISTS bronze.campaign_skus;
DROP TABLE IF EXISTS bronze.cities;
DROP TABLE IF EXISTS bronze.customer_contacts;
DROP TABLE IF EXISTS bronze.CUST_MASTER;
DROP TABLE IF EXISTS bronze.dim_order;
DROP TABLE IF EXISTS bronze.exchange_rates;
DROP TABLE IF EXISTS bronze.inventory;
DROP TABLE IF EXISTS bronze.INVOICES;
DROP TABLE IF EXISTS bronze.INVOICE_LINES;
DROP TABLE IF EXISTS bronze.ORDERS_2025;
DROP TABLE IF EXISTS bronze.ORDERS_2026;
DROP TABLE IF EXISTS bronze.order_line_items;
DROP TABLE IF EXISTS bronze.payments;
DROP TABLE IF EXISTS bronze.products;
DROP TABLE IF EXISTS bronze.regions;
DROP TABLE IF EXISTS bronze.sales_targets;
DROP TABLE IF EXISTS bronze.security;
DROP TABLE IF EXISTS bronze.shipments;
DROP TABLE IF EXISTS bronze.subcategories;
DROP TABLE IF EXISTS bronze.user_details;
GO

CREATE TABLE bronze.Address (
    AddressID       VARCHAR(50),
    Street          VARCHAR(50),
    CityID          VARCHAR(50),
    ZipCode         VARCHAR(50)
);

CREATE TABLE bronze.CAMPAIGN_LOG (
    CampaignID      VARCHAR(50),
    CampaignName    VARCHAR(50),
    StartDate       VARCHAR(50),
    EndDate         VARCHAR(50)
);

CREATE TABLE bronze.campaign_skus (
    CampaignID      VARCHAR(50),
    ProductKey      VARCHAR(50)
);

CREATE TABLE bronze.cities (
    CityID          VARCHAR(50),
    CityName        VARCHAR(50),
    RegionID        VARCHAR(50)
);

CREATE TABLE bronze.customer_contacts (
    CustomerID      VARCHAR(50),
    Email           VARCHAR(255),
    Phone           VARCHAR(50),
    IsPrimary       INT
);

CREATE TABLE bronze.CUST_MASTER (
    CustomerID      VARCHAR(50),
    FirstName       VARCHAR(50),
    LastName        VARCHAR(50),
    DOB             VARCHAR(50),
    AddressID       VARCHAR(50)
);

CREATE TABLE bronze.dim_order (
    OrderTypeID     VARCHAR(50),
    OrderChannel    VARCHAR(50)
);

CREATE TABLE bronze.exchange_rates (
    Date            VARCHAR(50),
    Currency        VARCHAR(50),
    RateToUSD       VARCHAR(50)
);

CREATE TABLE bronze.inventory (
    ProductKey      VARCHAR(50),
    WarehouseID     VARCHAR(50),
    StockQuantity   VARCHAR(50)
);

CREATE TABLE bronze.INVOICES (
    InvoiceID       VARCHAR(50),
    OrderID         VARCHAR(50),
    InvoiceDate     VARCHAR(50),
    TaxAmount       VARCHAR(50)
);

CREATE TABLE bronze.INVOICE_LINES (
    InvoiceLineID   VARCHAR(50),
    InvoiceID       VARCHAR(50),
    ProductKey      VARCHAR(50),
    BilledQuantity  VARCHAR(50),
    LineTotal       VARCHAR(50)
);

CREATE TABLE bronze.ORDERS_2025 (
    OrderID         VARCHAR(50),
    CustomerID      VARCHAR(50),
    OrderDate       VARCHAR(50),
    OrderTypeID     VARCHAR(50),
    Status          VARCHAR(50)
);

CREATE TABLE bronze.ORDERS_2026 (
    OrderID         VARCHAR(50),
    CustomerID      VARCHAR(50),
    OrderDate       VARCHAR(50),
    OrderTypeID     VARCHAR(50),
    Status          VARCHAR(50)
);

CREATE TABLE bronze.order_line_items (
    LineItemID      VARCHAR(50),
    OrderID         VARCHAR(50),
    ProductKey      VARCHAR(50),
    Quantity        VARCHAR(50),
    UnitPrice       VARCHAR(50),
    DiscountAmount  VARCHAR(50)
);

CREATE TABLE bronze.payments (
    PaymentID       VARCHAR(50),
    InvoiceID       VARCHAR(50),
    AmountPaid      VARCHAR(50),
    PaymentMethod   VARCHAR(50),
    PaymentDate     VARCHAR(50)
);

CREATE TABLE bronze.products (
    ProductKey      VARCHAR(50),
    ProductName     VARCHAR(50),
    SubcatID        VARCHAR(50),
    BasePrice       VARCHAR(50)
);

CREATE TABLE bronze.regions (
    RegionID        VARCHAR(50),
    RegionName      VARCHAR(50)
);

CREATE TABLE bronze.sales_targets (
    RegionID        VARCHAR(50),
    TargetMonth     VARCHAR(50),
    TargetRevenue   VARCHAR(50)
);

CREATE TABLE bronze.security (
    UserID          VARCHAR(50),
    Role            VARCHAR(50),
    RegionAccess    VARCHAR(50)
);

CREATE TABLE bronze.shipments (
    ShipmentID      VARCHAR(50),
    OrderID         VARCHAR(50),
    ShipDate        VARCHAR(50),
    Carrier         VARCHAR(50),
    TrackingCode    VARCHAR(50)
);

CREATE TABLE bronze.subcategories (
    SubcatID        VARCHAR(50),
    SubCategoryName VARCHAR(50),
    ParentCategory  VARCHAR(50)
);

CREATE TABLE bronze.user_details (
    UserID          VARCHAR(50),
    Username        VARCHAR(50),
    EmployeeID      VARCHAR(50)
);
GO