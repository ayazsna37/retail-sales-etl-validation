-- ==========================================
-- DAY 2: SOURCE CHANGES + INCREMENTAL ETL LOAD
-- ==========================================

-- 1. Simulate Day-2 Business Activity in Source (OLTP)
UPDATE retail_src.raw_customers
SET city = 'Pune', updated_at = '2026-11-20 08:00:00'
WHERE customer_id = 'CUST-101';

UPDATE retail_src.raw_customers
SET city = 'Hyderabad', updated_at = '2026-11-20 08:15:00'
WHERE customer_id = 'CUST-104';

INSERT INTO retail_src.raw_customers VALUES
('CUST-107', 'Kabir Das', 'kabir@example.com', 'Kolkata', 'Consumer', '2026-11-20 08:30:00');

INSERT INTO retail_src.raw_sales VALUES
('ORD-1009', '2026-11-20', 'CUST-101', 'PROD-203', 'STR-99', 1, 320.00, 0.00,  'Completed', '2026-11-20 10:00:00'),
('ORD-1010', '2026-11-20', 'CUST-107', 'PROD-201', 'STR-02', 4, 25.00,  10.00, 'Completed', '2026-11-20 11:00:00'),
('ORD-1013', '2026-11-20', 'CUST-102', 'PROD-202', 'STR-02', 1, 80.00,  0.00,  'Returned',  '2026-11-20 11:30:00'),
('ORD-1011', '2026-11-20', 'CUST-104', 'PROD-205', 'STR-04', 1, 450.00, 5.00,  'Completed', '2026-11-20 12:00:00'),
('ORD-1012', '2026-11-20', 'CUST-105', 'PROD-206', 'STR-01', 2, 40.00,  0.00,  'Completed', '2026-11-20 13:00:00');

-- 2. Extract Day-2 Delta -> Staging
TRUNCATE TABLE retail_stg.stg_customers, retail_stg.stg_sales;

INSERT INTO retail_stg.stg_customers
SELECT * FROM retail_src.raw_customers
WHERE updated_at > (SELECT last_loaded_at FROM retail_dw.etl_watermark_control WHERE pipeline_name = 'retail_sales_load');

INSERT INTO retail_stg.stg_sales
SELECT * FROM retail_src.raw_sales
WHERE updated_at > (SELECT last_loaded_at FROM retail_dw.etl_watermark_control WHERE pipeline_name = 'retail_sales_load')
  AND updated_at <= '2026-11-20 12:30:00';

-- 3. Apply SCD Type 2 Updates on dim_customer
UPDATE retail_dw.dim_customer d
SET effective_end_date = '2026-11-19',
    is_current = FALSE
FROM retail_stg.stg_customers s
WHERE d.customer_id = s.customer_id
  AND d.is_current = TRUE
  AND d.city <> s.city
  AND d.segment = 'Consumer';

INSERT INTO retail_dw.dim_customer (customer_id, customer_name, email, city, segment, effective_start_date, effective_end_date, is_current)
SELECT
    s.customer_id,
    TRIM(s.customer_name),
    s.email,
    TRIM(s.city),
    TRIM(s.segment),
    '2026-11-20'::DATE,
    '9999-12-31'::DATE,
    TRUE
FROM retail_stg.stg_customers s;

-- 4. Incremental Insert into fact_sales
INSERT INTO retail_dw.fact_sales (order_id, customer_sk, product_sk, store_sk, date_sk, quantity, unit_price, discount_pct, net_amount)
SELECT
    s.order_id,
    c.customer_sk,
    p.product_sk,
    COALESCE(st.store_sk, 999) AS store_sk,
    d.date_sk,
    s.quantity,
    s.unit_price,
    s.discount_pct,
    ROUND(s.quantity * s.unit_price, 2) AS net_amount
FROM retail_stg.stg_sales s
JOIN retail_dw.dim_customer c ON s.customer_id = c.customer_id AND c.is_current = TRUE
JOIN retail_dw.dim_product p  ON s.product_id = p.product_id
LEFT JOIN retail_dw.dim_store st ON s.store_id = st.store_id
JOIN retail_dw.dim_date d     ON s.order_date = d.full_date
WHERE s.order_status <> 'Cancelled';

-- 5. Advance High-Water Mark
UPDATE retail_dw.etl_watermark_control
SET last_loaded_at = '2026-11-20 14:00:00'
WHERE pipeline_name = 'retail_sales_load';