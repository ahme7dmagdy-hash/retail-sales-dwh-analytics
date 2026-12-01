# Retail Sales Data Warehouse & Commercial Analytics Suite (`sls`)

**Author:** Ahmed Magdy | [GitHub](https://github.com/ahme7dmagdy-hash) | [LinkedIn](www.linkedin.com/in/ahmed-magdy-54a3432aa)

An end-to-end **SQL Server Data Warehouse** and **Business Intelligence Analytics** solution built on a **Medallion Architecture (Bronze $\rightarrow$ Silver $\rightarrow$ Gold)**. The pipeline ingests 22 multi-delimiter raw retail, logistics, FX rate, inventory, and quota datasets, enforces automated data quality and anomaly logging, models a partitioned Star Schema (`sls`), exposes governed semantic views for Power BI, and delivers 7 modular commercial analytics suites.

---

## Architecture & Pipeline Workflow

```text
[22 Raw CSV Sources (Mixed Delimiters: ',', ';', '|', '\t')]
                             │
                             ▼
┌─────────────────────────────────────────────────────────────┐
│  BRONZE LAYER (Schema-on-Read Ingestion)                    │
│  • 02_bronze_ddl.sql & 03_bronze_load.sql                   │
│  • Raw landing tables preserving source fidelity            │
└────────────────────────────┬────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────┐
│  SILVER LAYER (Cleansing, Standardization & DQ Auditing)    │
│  • 04_silver_ddl.sql & 05_silver_load_procedure.sql         │
│  • Stored Procedure: silver.usp_LoadSilverLayer             │
│  • Automated anomaly logging via silver.error_log &         │
│    silver.vw_DailyDataQualityAlert                          │
└────────────────────────────┬────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────┐
│  GOLD LAYER (Partitioned Star Schema & Indexes)             │
│  • 07_gold_star_schema_ddl.sql (Yearly DateKey Partitions &  │
│    Covering Nonclustered Indexes)                           │
│  • 08_gold_load_procedure.sql (gold.usp_LoadGoldLayer)      │
│  • 09_gold_validation_checks.sql (Integrity & Grain Checks) │
└────────────────────────────┬────────────────────────────────┘
                             │
             ┌───────────────┴───────────────┐
             ▼                               ▼
┌─────────────────────────┐     ┌─────────────────────────────┐
│  BI SEMANTIC LAYER      │     │  COMMERCIAL ANALYTICS SUITE │
│  • 5 Power BI Views     │     │  • 7 Modular SQL Suites     │
│  • Row-Level Security   │     │  • Executive KPIs & Audits  │
└─────────────────────────┘     └─────────────────────────────┘
