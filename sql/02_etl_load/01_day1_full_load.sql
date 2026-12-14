-- ==========================================
-- DAY 1: FULL LOAD (SOURCE -> STAGING -> DW)
-- ==========================================

-- 1. Truncate Staging & Target Tables (preserve dim_date)
TRUNCATE TABLE retail_stg.stg_customers, retail_stg.stg_products, retail_stg.stg_stores, retail_stg.stg_sales;
TRUNCATE TABLE retail_dw.fact_sales, retail_dw.dim_customer, retail_dw.dim_product, retail_dw.dim_store RESTART IDENTITY;

-- 2. Extract Source -> Staging
INSERT INTO retail_stg.stg_customers SELECT * FROM retail_src.raw_customers;
INSERT INTO retail_stg.stg_products  SELECT * FROM retail_src.raw_products;
INSERT INTO retail_stg.stg_stores    SELECT * FROM retail_src.raw_stores;
INSERT INTO retail_stg.stg_sales     SELECT * FROM retail_src.raw_sales;

-- 3. Load SCD Type 1 Dimensions (dim_product, dim_store)
INSERT INTO retail_dw.dim_product (product_id, product_name, category, unit_price)
SELECT product_id, TRIM(product_name), TRIM(category), unit_price
FROM retail_stg.stg_products;

INSERT INTO retail_dw.dim_store (store_id, store_name, city, region)
SELECT store_id, TRIM(store_name), TRIM(city), TRIM(region)
FROM retail_stg.stg_stores;

-- 4. Load SCD Type 2 Dimension (dim_customer)
INSERT INTO retail_dw.dim_customer (customer_id, customer_name, email, city, segment, effective_start_date, effective_end_date, is_current)
SELECT
    customer_id,
    TRIM(customer_name),
    email,
    TRIM(city),
    TRIM(segment),
    '2026-11-01'::DATE,
    '9999-12-31'::DATE,
    TRUE
FROM retail_stg.stg_customers;

-- 5. Load Fact Table (fact_sales)
INSERT INTO retail_dw.fact_sales (order_id, customer_sk, product_sk, store_sk, date_sk, quantity, unit_price, discount_pct, net_amount)
SELECT
    s.order_id,
    c.customer_sk,
    p.product_sk,
    st.store_sk,
    d.date_sk,
    s.quantity,
    s.unit_price,
    s.discount_pct,
    ROUND(s.quantity * s.unit_price * (1 - s.discount_pct / 100.0), 2) AS net_amount
FROM retail_stg.stg_sales s
JOIN retail_dw.dim_customer c ON s.customer_id = c.customer_id AND c.is_current = TRUE
JOIN retail_dw.dim_product p  ON s.product_id = p.product_id
JOIN retail_dw.dim_store st   ON s.store_id = st.store_id
JOIN retail_dw.dim_date d     ON s.order_date = d.full_date
WHERE s.order_status <> 'Cancelled';

-- 6. Record Day-1 High-Water Mark
INSERT INTO retail_dw.etl_watermark_control (pipeline_name, last_loaded_at)
VALUES ('retail_sales_load', '2026-11-15 17:30:00')
ON CONFLICT (pipeline_name) DO UPDATE SET last_loaded_at = EXCLUDED.last_loaded_at;