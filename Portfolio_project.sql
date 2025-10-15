-- 1:Change-over-time
-- Analyze Sales Performance Over Time
-- firstly years
SELECT 
	YEAR(order_date) order_year,
	SUM(sales_amount) total_sales,
	COUNT(DISTINCT customer_key) total_customers,
	SUM(quantity) as total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY YEAR(order_date)
ORDER BY YEAR(order_date)
;
-- Drill down to months regardless the years
SELECT 
	MONTH(order_date) order_month,
	SUM(sales_amount) total_sales,
	COUNT(DISTINCT customer_key) total_customers,
	SUM(quantity) as total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY MONTH(order_date)
ORDER BY MONTH(order_date)
;


-- Drill down to months With their years

SELECT 
	YEAR(order_date) order_year,
	MONTH(order_date) order_month,
	SUM(sales_amount) total_sales,
	COUNT(DISTINCT customer_key) total_customers,
	SUM(quantity) as total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY YEAR(order_date), MONTH(order_date)
ORDER BY YEAR(order_date), MONTH(order_date)
;

--with DATETRUNC

SELECT 
	DATETRUNC(MONTH, order_date) order_date,
	SUM(sales_amount) total_sales,
	COUNT(DISTINCT customer_key) total_customers,
	SUM(quantity) as total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY DATETRUNC(MONTH, order_date)
ORDER BY DATETRUNC(MONTH, order_date)
;

--with FORMAT

SELECT 
	FORMAT(order_date,'yyyy-MMM') order_date,
	SUM(sales_amount) total_sales,
	COUNT(DISTINCT customer_key) total_customers,
	SUM(quantity) as total_quantity
FROM gold.fact_sales
WHERE order_date IS NOT NULL
GROUP BY FORMAT(order_date,'yyyy-MMM')
ORDER BY FORMAT(order_date,'yyyy-MMM')
;


--2: Cumulative Analysis
--Calculate total sales per month 
--and the running total of sales over time
SELECT 
	order_date,	
	total_sales,
	SUM(total_sales) OVER(ORDER BY order_date) AS running_total_sales
FROM
(
	SELECT 
	DATETRUNC(MONTH, order_date) AS order_date,
	SUM(sales_amount) AS total_sales
	FROM gold.fact_sales
	WHERE order_date IS NOT NULL
	GROUP BY DATETRUNC(MONTH, order_date)
) t
;
--Calculate total sales per month 
--and the running total of sales over time
--moving average

SELECT 
	order_date,	
	total_sales,
	SUM(total_sales) OVER(ORDER BY order_date) AS running_total_sales,
	AVG(avg_price) OVER(ORDER BY order_date) AS moving_avg_price
FROM
(
	SELECT 
		DATETRUNC(MONTH, order_date) AS order_date,
		SUM(sales_amount) AS total_sales,
		AVG(price) AS avg_price
	FROM gold.fact_sales
	WHERE order_date IS NOT NULL
	GROUP BY DATETRUNC(MONTH, order_date)
) t
;

--3: Performance Analysis
/* Analyze the yearly performance of products
by comparing each product's sales to both
its average sales performance and the previous year's sales */

--part one with subquery
SELECT
	order_year,
	product_name,
	current_sales,
	AVG(current_sales) OVER(PARTITION BY product_name) AS avg_sales
FROM
(
SELECT
	YEAR( f.order_date) AS order_year,
	p.product_name AS product_name,
	SUM(f.sales_amount) AS current_sales
FROM gold.fact_sales f
LEFT JOIN gold.dim_products p
ON f.product_key = p.product_key
WHERE f.order_date IS NOT NULL
GROUP BY 
	YEAR(f.order_date),
	p.product_name
)t
ORDER BY product_name,order_year
;


-- task by CTE

WITH yearly_product_sales AS(
SELECT
	YEAR( f.order_date) AS order_year,
	p.product_name AS product_name,
	SUM(f.sales_amount) AS current_sales
FROM gold.fact_sales f
LEFT JOIN gold.dim_products p
ON f.product_key = p.product_key
WHERE f.order_date IS NOT NULL
GROUP BY 
	YEAR(f.order_date),
	p.product_name
)
SELECT 
order_year,
product_name,
current_sales,
AVG(current_sales) OVER(PARTITION BY product_name) AS avg_sales,
current_sales - AVG(current_sales) OVER(PARTITION BY product_name) AS diff_avg,
CASE WHEN current_sales - AVG(current_sales) OVER(PARTITION BY product_name) > 0 THEN 'Above Avg'
	 WHEN current_sales - AVG(current_sales) OVER(PARTITION BY product_name) < 0 THEN 'Below Avg'
	 ELSE 'Avg'
END AS change_avg,
LAG(current_sales) OVER(PARTITION BY product_name ORDER BY order_year) AS prev_year_sales,
current_sales - LAG(current_sales) OVER(PARTITION BY product_name ORDER BY order_year) AS diff_prev,
CASE WHEN current_sales - LAG(current_sales) OVER(PARTITION BY product_name ORDER BY order_year) > 0 THEN 'Increase'
	 WHEN current_sales -LAG(current_sales) OVER(PARTITION BY product_name ORDER BY order_year) < 0 THEN 'Decrease'
	 ELSE 'no change'
END AS prev_change
FROM yearly_product_sales
ORDER BY product_name, order_year


--4: Part-to-whole
-- Which categories contibute the most to overall sales?
WITH category_sales AS(
SELECT
	p.category AS category ,
	SUM(f.sales_amount) AS total_sales
FROM gold.fact_sales f
LEFT JOIN gold.dim_products p
ON f.product_key = p.product_key
GROUP BY p.category)

SELECT 
category ,
total_sales,
SUM(total_sales) OVER() AS overall_sales,
CONCAT(ROUND((CAST(total_sales AS FLOAT)/SUM(total_sales) OVER())*100,2),'%') AS percentage_of_total
FROM category_sales
ORDER BY total_sales DESC;


-- 5:Data Segmentation
-- Segment products into cost ranges and count how many products fall into each segment.
WITH product_segments AS(
SELECT 
product_name,
cost,
CASE WHEN cost < 100 THEN 'Below 100'
	WHEN cost > 100 AND cost < 500 THEN '100-500'
	WHEN cost > 500 AND cost < 1000 THEN '500-1000'
	ELSE 'Above 1000'
END cost_range,
product_key
FROM gold.dim_products)


SELECT 
cost_range,
COUNT(product_key) AS total_products
FROM product_segments
GROUP BY cost_range;



/* Group customers into three segments based on their spending behavior:
	- VIP: Customers with at least 12 months of history and spending more than 5000.
	- Regular: Customers with at least 12 months of history but spending less than 5000.
	- New: Customers with a lifespan less than 12 months.
   And find the total number of customers by each group
*/

WITH customer_seg_cte AS
(
	SELECT 
	c.customer_key,
	SUM(f.sales_amount) AS total_sales,
	MIN(order_date) first_order,
	MAX(order_date) last_ordes,
	DATEDIFF(MONTH,MIN(order_date),MAX(order_date)) AS lifespan,
	CASE WHEN DATEDIFF(MONTH,MIN(order_date),MAX(order_date)) >= 12 AND SUM(f.sales_amount) > 5000 THEN 'VIP'
		WHEN DATEDIFF(MONTH,MIN(order_date),MAX(order_date)) >= 12 AND SUM(f.sales_amount) < 5000 THEN 'Regular'
		WHEN DATEDIFF(MONTH,MIN(order_date),MAX(order_date)) < 12 THEN 'New'
		ELSE 'Other'
	END customer_segment
	FROM gold.fact_sales f
	LEFT JOIN gold.dim_customers c
	ON f.customer_key = c.customer_key
	GROUP BY c.customer_key
)
SELECT 
customer_segment,
COUNT(customer_key) AS total_customers
FROM customer_seg_cte
GROUP BY customer_segment;

/* 
===========================================================================================
Customer Report
===========================================================================================
Purpose:
	- This report consolidates key customer metrics and behaviors

Highlights:
	1. Gathers essential fields such as names, ages, and transaction details.
	2. Segments customers into categories (VIP, Regular, New) and age groups.
	3. Aggregates customer-level metrics:
		- total orders
		- total sales
		- total quantity purchased
		- total products
		- lifespan (in months)
	4. Calculates valuable KPIs:
		- recency (month since last order)
		- average order value
		- average monthly spend
===========================================================================================
*/

/*
===========================================================================================
1) Base Query: Retrieves core columns from tables
===========================================================================================
*/
CREATE VIEW gold.report_customers AS
WITH base_query AS
(
SELECT 
f.order_number,
f.order_date,
f.product_key,
f.sales_amount,
f.quantity,
c.customer_key,
c.customer_number,
CONCAT(c.first_name,' ',c.last_name) AS customer_name,
DATEDIFF(YEAR,c.birthdate,GETDATE()) AS age
FROM gold.fact_sales f
LEFT JOIN gold.dim_customers c
ON c.customer_key = f.customer_key
WHERE f.order_date IS NOT NULL
),customer_aggregation AS(
-- 2)Cusotmer Aggregations: Summarize key metrics 
SELECT 
	customer_key,
	customer_number,
	customer_name,
	age,
	COUNT(DISTINCT order_number) AS total_orders,
	SUM(sales_amount) AS total_sales,
	SUM(quantity) AS total_quantity,
	COUNT(DISTINCT product_key) AS total_products,
	MAX(order_date) last_order_date,
	DATEDIFF(MONTH,MIN(order_date),MAX(order_date)) AS lifespan
FROM base_query
GROUP BY 
	customer_key,
	customer_number,
	customer_name,
	age
)

SELECT 
	customer_key,
	customer_number,
	customer_name,
	age,
	CASE WHEN age < 20 THEN 'Under 20'
		WHEN age BETWEEN 20 AND 29 THEN'20 - 29'
		WHEN age BETWEEN 30 AND 39 THEN'30 - 39'
		WHEN age BETWEEN 40 AND 49 THEN'40 - 49'
		ELSE '50 and Above'
	END AS age_range,
	CASE WHEN lifespan >=12 AND total_sales > 5000 THEN 'VIP'
		WHEN lifespan >=12 AND total_sales < 5000 THEN 'Regular'
		ELSE 'New'
	END customer_segment,
	total_orders,
	total_sales,
	total_quantity,
	total_products,
	last_order_date,
	DATEDIFF(MONTH,last_order_date,GETDATE()) AS recency,
	lifespan,
	CASE WHEN total_orders = 0 THEN total_sales
		ELSE total_sales / total_orders 
	END AS avg_order_value,
	CASE WHEN lifespan = 0 THEN total_sales
		ELSE total_sales / lifespan
	END AS avg_monthly_spend
FROM customer_aggregation
;

/* 
===========================================================================================
Product Report
===========================================================================================
Purpose:
	- This report consolidates key product metrics and behaviors

Highlights:
	1. Gathers essential fields such as product name, category,subcategory, and cost .
	2. Segments products by revenue to identify High-Performers, Mid-Range, or Low_performers .
	3. Aggregates customer-level metrics:
		- total orders
		- total sales
		- total quantity sold
		- total customers (unique)
		- lifespan (in months)
	4. Calculates valuable KPIs:
		- recency (month since last order)
		- average order revenue (AOR)
		- average monthly revenue
===========================================================================================
*/
CREATE VIEW gold.report_products AS

WITH base_query AS (
/*---------------------------------------------------------------------------
1) Base Query: Retrieves core columns from fact_sales and dim_products
---------------------------------------------------------------------------*/
    SELECT
	    f.order_number,
        f.order_date,
		f.customer_key,
        f.sales_amount,
        f.quantity,
        p.product_key,
        p.product_name,
        p.category,
        p.subcategory,
        p.cost
    FROM gold.fact_sales f
    LEFT JOIN gold.dim_products p
        ON f.product_key = p.product_key
    WHERE order_date IS NOT NULL  -- only consider valid sales dates
),

product_aggregations AS (
/*---------------------------------------------------------------------------
2) Product Aggregations: Summarizes key metrics at the product level
---------------------------------------------------------------------------*/
SELECT
    product_key,
    product_name,
    category,
    subcategory,
    cost,
    DATEDIFF(MONTH, MIN(order_date), MAX(order_date)) AS lifespan,
    MAX(order_date) AS last_sale_date,
    COUNT(DISTINCT order_number) AS total_orders,
	COUNT(DISTINCT customer_key) AS total_customers,
    SUM(sales_amount) AS total_sales,
    SUM(quantity) AS total_quantity,
	ROUND(AVG(CAST(sales_amount AS FLOAT) / NULLIF(quantity, 0)),1) AS avg_selling_price
FROM base_query

GROUP BY
    product_key,
    product_name,
    category,
    subcategory,
    cost
)

/*---------------------------------------------------------------------------
  3) Final Query: Combines all product results into one output
---------------------------------------------------------------------------*/
SELECT 
	product_key,
	product_name,
	category,
	subcategory,
	cost,
	last_sale_date,
	DATEDIFF(MONTH, last_sale_date, GETDATE()) AS recency_in_months,
	CASE
		WHEN total_sales > 50000 THEN 'High-Performer'
		WHEN total_sales >= 10000 THEN 'Mid-Range'
		ELSE 'Low-Performer'
	END AS product_segment,
	lifespan,
	total_orders,
	total_sales,
	total_quantity,
	total_customers,
	avg_selling_price,
	-- Average Order Revenue (AOR)
	CASE 
		WHEN total_orders = 0 THEN 0
		ELSE total_sales / total_orders
	END AS avg_order_revenue,

	-- Average Monthly Revenue
	CASE
		WHEN lifespan = 0 THEN total_sales
		ELSE total_sales / lifespan
	END AS avg_monthly_revenue

FROM product_aggregations 