 /* ============================================================================
   SCRIPT  01_init_database_and_schemas.sql
   PURPOSE Initialize the 'sls' Data Warehouse, Medallion schemas, and helpers
============================================================================ */

USE master;
GO

IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = 'sls')
BEGIN
    CREATE DATABASE sls;
    PRINT 'Database sls created successfully.';
END
ELSE
BEGIN
    PRINT 'Database sls already exists.';
END;
GO

USE sls;
GO

IF NOT EXISTS (SELECT name FROM sys.schemas WHERE name = 'bronze')
BEGIN
    EXEC('CREATE SCHEMA bronze;');
    PRINT 'Schema bronze created successfully.';
END
ELSE
BEGIN
    PRINT 'Schema bronze already exists.'
END;
GO

IF NOT EXISTS (SELECT name FROM sys.schemas WHERE name = 'silver')
BEGIN
    EXEC('CREATE SCHEMA silver;');
    PRINT 'Schema silver created successfully.'
END
ELSE
BEGIN
    PRINT 'Schema silver already exists.'
END;
GO

IF NOT EXISTS (SELECT name FROM sys.schemas WHERE name = 'gold')
BEGIN
    EXEC('CREATE SCHEMA gold;');
    PRINT 'Schema gold created successfully.';
END
ELSE
BEGIN
    PRINT 'Schema gold already exists.'
END;
GO

-- Helper Scalar Function used across Silver Layer string standardization
CREATE OR ALTER FUNCTION silver.InitCap (@InputString NVARCHAR(255))
RETURNS NVARCHAR(255)
AS
BEGIN
    DECLARE @Index INT = 1,
            @Char NCHAR(1),
            @PrevChar NCHAR(1) = ' ',
            @OutputString NVARCHAR(255) = LOWER(@InputString);

    IF @InputString IS NULL RETURN NULL;

    WHILE @Index = LEN(@OutputString)
    BEGIN
        SET @Char = SUBSTRING(@OutputString, @Index, 1);
        IF @PrevChar IN (' ', '-', '', '_')
            SET @OutputString = STUFF(@OutputString, @Index, 1, UPPER(@Char));
        SET @PrevChar = @Char;
        SET @Index += 1;
    END

    RETURN @OutputString;
END;
GO