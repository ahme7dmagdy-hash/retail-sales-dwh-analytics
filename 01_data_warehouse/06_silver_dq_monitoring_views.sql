/* ============================================================================
   SCRIPT:  06_silver_dq_monitoring_views.sql
   PURPOSE: Create Data Quality Monitoring Views on top of silver.error_log
============================================================================ */

USE sls;
GO

CREATE OR ALTER VIEW silver.vw_DailyDataQualityAlert AS
SELECT 
    TableName,
    ErrorReason,
    COUNT(*) AS TotalAnomalies,
    STRING_AGG(CAST(RawDataKey AS VARCHAR(MAX)), ', ') WITHIN GROUP (ORDER BY RawDataKey) AS SampleAffectedKeys,
    MAX(LoggedAt) AS LastLoggedAt
FROM silver.error_log
GROUP BY 
    TableName,
    ErrorReason;
GO

SELECT * FROM silver.vw_DailyDataQualityAlert;
GO