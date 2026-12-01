/* ============================================================================
   SCRIPT:  03_bronze_load.sql
   PURPOSE: Truncate and BULK INSERT raw CSV files into Bronze tables
   NOTE:    Handles mixed delimiters (',', ';', '|', and tab '\t')
============================================================================ */

USE sls;
GO

TRUNCATE TABLE bronze.Address;
TRUNCATE TABLE bronze.CAMPAIGN_LOG;
TRUNCATE TABLE bronze.campaign_skus;
TRUNCATE TABLE bronze.cities;
TRUNCATE TABLE bronze.customer_contacts;
TRUNCATE TABLE bronze.CUST_MASTER;
TRUNCATE TABLE bronze.dim_order;
TRUNCATE TABLE bronze.exchange_rates;
TRUNCATE TABLE bronze.inventory;
TRUNCATE TABLE bronze.INVOICES;
TRUNCATE TABLE bronze.INVOICE_LINES;
TRUNCATE TABLE bronze.ORDERS_2025;
TRUNCATE TABLE bronze.ORDERS_2026;
TRUNCATE TABLE bronze.order_line_items;
TRUNCATE TABLE bronze.payments;
TRUNCATE TABLE bronze.products;
TRUNCATE TABLE bronze.regions;
TRUNCATE TABLE bronze.sales_targets;
TRUNCATE TABLE bronze.security;
TRUNCATE TABLE bronze.shipments;
TRUNCATE TABLE bronze.subcategories;
TRUNCATE TABLE bronze.user_details;
GO

BULK INSERT bronze.Address
FROM 'E:\Carrier\Project\SQL\MasterProject\Address.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.CAMPAIGN_LOG
FROM 'E:\Carrier\Project\SQL\MasterProject\CAMPAIGN_LOG.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.campaign_skus
FROM 'E:\Carrier\Project\SQL\MasterProject\campaign_skus.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.cities
FROM 'E:\Carrier\Project\SQL\MasterProject\cities.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.customer_contacts
FROM 'E:\Carrier\Project\SQL\MasterProject\customer_contacts.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.CUST_MASTER
FROM 'E:\Carrier\Project\SQL\MasterProject\CUST_MASTER.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ';', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.dim_order
FROM 'E:\Carrier\Project\SQL\MasterProject\dim_order.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.exchange_rates
FROM 'E:\Carrier\Project\SQL\MasterProject\exchange_rates.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.inventory
FROM 'E:\Carrier\Project\SQL\MasterProject\inventory.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.INVOICES
FROM 'E:\Carrier\Project\SQL\MasterProject\INVOICES.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.INVOICE_LINES
FROM 'E:\Carrier\Project\SQL\MasterProject\INVOICE_LINES.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.ORDERS_2025
FROM 'E:\Carrier\Project\SQL\MasterProject\ORDERS_2025.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = '|', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.ORDERS_2026
FROM 'E:\Carrier\Project\SQL\MasterProject\ORDERS_2026.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = '	', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.order_line_items
FROM 'E:\Carrier\Project\SQL\MasterProject\order_line_items.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.payments
FROM 'E:\Carrier\Project\SQL\MasterProject\payments.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.products
FROM 'E:\Carrier\Project\SQL\MasterProject\products.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.regions
FROM 'E:\Carrier\Project\SQL\MasterProject\regions.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.sales_targets
FROM 'E:\Carrier\Project\SQL\MasterProject\sales_targets.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.security
FROM 'E:\Carrier\Project\SQL\MasterProject\security.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.shipments
FROM 'E:\Carrier\Project\SQL\MasterProject\shipments.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.subcategories
FROM 'E:\Carrier\Project\SQL\MasterProject\subcategories.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);

BULK INSERT bronze.user_details
FROM 'E:\Carrier\Project\SQL\MasterProject\user_details.csv'
WITH (FORMAT = 'CSV', FIRSTROW = 2, FIELDTERMINATOR = ',', ROWTERMINATOR = '0x0a', CODEPAGE = '65001', TABLOCK);
GO