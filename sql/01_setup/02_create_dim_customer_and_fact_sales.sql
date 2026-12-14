create table retail_dw.dim_customer (
customer_sk SERIAL PRIMARY key,
customer_id VARCHAR(20) NOT null, -- Note: Do NOT put UNIQUE on customer_id here! because of SCD Type 2.
customer_name VARCHAR(100) NOT null,
email VARCHAR(100),
city VARCHAR(50) NOT null,
segment VARCHAR(30),
effective_start_date DATE NOT null,
effective_end_date DATE NOT null,
is_current BOOLEAN NOT null
);

create table retail_dw.fact_sales (
sales_sk serial primary key,
order_id varchar(20) not null,
customer_sk int,
product_sk int,
store_sk int,
date_sk int,
quantity INT,
unit_price NUMERIC(10,2),
discount_pct NUMERIC(5,2), 
net_amount NUMERIC(12,2), 
loaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);