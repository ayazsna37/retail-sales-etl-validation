# Retail Sales ETL Data Validation Suite

An end-to-end ETL and Data Warehouse QA project validating a 3-layer retail pipeline (`retail_src` -> `retail_stg` -> `retail_dw`) in **PostgreSQL**, using automated SQL exception queries and an **Excel** reconciliation & defect dashboard.

## Architecture & Star Schema
* **Source Layer (`retail_src`)**: `raw_customers`, `raw_products`, `raw_stores`, `raw_sales`
* **Staging Layer (`retail_stg`)**: `stg_customers`, `stg_products`, `stg_stores`, `stg_sales`
* **Data Warehouse (`retail_dw`)**:
  * **Dimensions**: `dim_customer` (SCD Type 2), `dim_product` (SCD Type 1), `dim_store` (SCD Type 1), `dim_date` (`YYYYMMDD` smart key)
  * **Fact**: `fact_sales`
  * **Control**: `etl_watermark_control` (tracks incremental High-Water Mark)

## Validation Coverage (6 ETL QA Pillars)
All test scripts in `sql/03_validation/retail_etl_validation_suite.sql` follow the **Exception Query pattern** (`0 rows = PASS`, `>= 1 row = FAIL`):

| Test ID | Validation Pillar | Target Table | Defects Caught |
| :--- | :--- | :--- | :--- |
| TC-01 | Null & Data Cleansing | `dim_customer` | `CUST-103` loaded with `NULL` email instead of default fallback |
| TC-02 | SCD Type 2 History Integrity | `dim_customer` | `CUST-104` left with 2 active (`is_current = TRUE`) records |
| TC-03 | Duplicate Key Check | `fact_sales` | `ORD-1011` duplicated due to `dim_customer` SCD Type 2 fan-out |
| TC-04 | Referential Integrity | `fact_sales` | `ORD-1009` loaded with orphan key `store_sk = 999` (`STR-99`) |
| TC-05 | Transformation Logic | `fact_sales` | Day-2 incremental load omitted discount calculation on `ORD-1010` & `ORD-1011` |
| TC-06 | Incremental Load & Status Filter | `fact_sales` | Dropped `ORD-1012` (watermark cutoff) and loaded `Returned` order `ORD-1013` |

## Excel Defect & Mismatch Report
Located in `reports/Retail_Sales_ETL_Defect_Report.xlsx`:
* **`Test_Execution_Log`**: Pass/fail log across all 6 validation test cases.
* **`Defect_Log`**: 7 categorized defects (`DEF-01` to `DEF-07`) with severity and root-cause analysis.
* **`XLOOKUP_Recon`**: Bidirectional source-vs-target reconciliation using `XLOOKUP` + `COUNTIF` to expose missing, extra, duplicate, and amount-mismatched orders.
* **`Summary_Dashboard`**: Pivot Tables summarizing defect counts and impacted rows by severity, table, and category.

## How to Run Locally
1. Create a PostgreSQL database (e.g., `etl_qa_bootcamp`) and connect via DBeaver or `psql`.
2. Execute setup scripts in `sql/01_setup/` in numerical order.
3. Execute ETL simulation scripts in `sql/02_etl_load/` (`01_day1_full_load.sql`, then `02_day2_incremental_load.sql`).
4. Run `sql/03_validation/retail_etl_validation_suite.sql` to reproduce all 6 test failures.