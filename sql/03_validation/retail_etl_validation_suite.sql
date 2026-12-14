-- TC-01: Null & Data Cleansing Check (dim_customer)
select customer_sk, customer_id, customer_name, email from retail_dw.dim_customer where email is null 
or trim(email) = ''
or customer_name <> trim(customer_name);

-- TC-02: SCD Type 2 History Integrity (dim_customer)
select customer_id, count(*) as active_rows from retail_dw.dim_customer
where is_current = true
group by customer_id
having count(*) > 1;

-- TC-03: Duplicate Key Check (fact_sales)
select order_id, count(*) as occurrences 
from retail_dw.fact_sales
group by order_id 
having count(*)>1;

-- TC-04: Referential Integrity / Orphan Key Check (fact_sales)
select t.order_id, t.customer_sk , t.date_sk , t.product_sk , t.store_sk 
from retail_dw.fact_sales t 
left join retail_dw.dim_customer dc on t.customer_sk = dc.customer_sk 
left join retail_dw.dim_date dd on t.date_sk = dd.date_sk 
left join retail_dw.dim_product dp on t.product_sk = dp.product_sk 
left join retail_dw.dim_store ds on t.store_sk = ds.store_sk 
where dc.customer_sk is null 
or dd.date_sk is null 
or dp.product_sk is null 
or ds.store_sk is null;

-- TC-05: Transformation Logic Check (fact_sales)
select t.order_id, t.net_amount as actual_amount,
round(t.quantity * t.unit_price * (1 - t.discount_pct/100.0), 2) as expected_amount
from retail_dw.fact_sales t 
where
t.net_amount <> round(t.quantity * t.unit_price * (1 - t.discount_pct/100.0), 2);

-- TC-06: Incremental Load & Status Filter (raw_sales vs fact_sales)
select order_id, 'Missing in target' as defect_type
from 
(select order_id from retail_src.raw_sales rs where rs.order_status = 'Completed'
except 
select order_id from retail_dw.fact_sales t ) as miss
union all
select order_id, 'Extra in target'
from
(select order_id from retail_dw.fact_sales t 
except 
select order_id from retail_src.raw_sales rs where rs.order_status = 'Completed') as extra
order by order_id, defect_type;
