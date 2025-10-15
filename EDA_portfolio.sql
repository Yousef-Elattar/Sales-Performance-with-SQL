--1: Database Exploration
--Explore all objects in the database
SELECT *
FROM INFORMATION_SCHEMA.TABLES;


--Explore all columns in the database
SELECT * 
FROM INFORMATION_SCHEMA.COLUMNS;

SELECT * 
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = 'dim_customers';

--2: Dimensions Exploration
-- Explore All countries our customers come from 
SELECT DISTINCT country
FROM gold.dim_customers;

-- Explore All categories "The Major Divisions"
SELECT DISTINCT category , subcategory , product_name
FROM gold.dim_products
ORDER BY 1,2,3;


--3: Date Exploration
-- Find the first and last order [boundries of order date]
-- How many years of sales are available
SELECT
	MIN(order_date) first_order_date,
	MAX(order_date) last_order_date,
	DATEDIFF(YEAR,MIN(order_date),MAX(order_date)) total_years
FROM gold.fact_sales;


-- Find the youngest and the oldest customer
SELECT 
	MIN(birthdate) oldest_birthdate, 
	DATEDIFF(YEAR,MIN(birthdate),GETDATE()) oldest_age,
	MAX(birthdate) youngest_birthdate,
	DATEDIFF(YEAR,MAX(birthdate),GETDATE()) youngest_age
FROM gold.dim_customers;

--4: Measures Exploration
-- Find the Total Sales
SELECT SUM(sales_amount) total_sales
FROM gold.fact_sales;

-- Find how many items are sold
SELECT SUM(quantity) total_items
FROM gold.fact_sales;

-- Find the average selling price
SELECT AVG(price) avg_price
FROM gold.fact_sales;

-- Find the total number of orders
SELECT COUNT(DISTINCT order_number) total_orders
FROM gold.fact_sales;

-- Find the total number of products
SELECT COUNT(product_key) total_products
FROM gold.dim_products;
SELECT COUNT(DISTINCT product_key) total_products
FROM gold.dim_products;

--Find the total number of customers
SELECT COUNT(customer_id) total_customers
FROM gold.dim_customers;

--Find the total number customers that has placed an orders
SELECT COUNT(DISTINCT customer_key) total_customers
FROM gold.fact_sales;




-- Generate a report that shows all key metrics of the business

SELECT 'Total Sales' AS measure_name, SUM(sales_amount) AS measure_value FROM gold.fact_sales
UNION ALL
SELECT 'Total Quantity' AS measure_name, SUM(quantity) AS measure_value FROM gold.fact_sales
UNION ALL 
SELECT 'Average Price' AS measure_name, AVG(price) AS measure_value FROM gold.fact_sales
UNION ALL
SELECT 'Total Orders' AS measure_name, COUNT(DISTINCT order_number) AS measure_value FROM gold.fact_sales
UNION ALL
SELECT 'Total Products' AS measure_name, COUNT(product_key) AS measure_value FROM gold.dim_products
UNION ALL
SELECT 'Total Customers' AS measure_name, COUNT(customer_id) AS measure_value FROM gold.dim_customers


--5: Magnitude Analysis
--Find the total number of customers by countries
SELECT 
country,
COUNT(customer_id) total_customers
FROM gold.dim_customers
GROUP BY country
ORDER BY COUNT(customer_id) DESC;


--Find the total customers by gender [measure = total_customer, dimension = gender]
SELECT 
gender,
COUNT(customer_id) total_customers
FROM gold.dim_customers
GROUP BY gender
ORDER BY COUNT(customer_id) DESC;



--Find the total products by category [measure = total_prodcuts, dimension = category]
SELECT 
category,
COUNT(product_id) total_products
FROM gold.dim_products
GROUP BY category
ORDER BY COUNT(product_id) DESC;


-- What is the average costs in each category?
SELECT 
category,
AVG(cost) avg_cost
FROM gold.dim_products
GROUP BY category
ORDER BY avg_cost DESC;


-- What is the total revenue generated for each category?
SELECT 
p.category,
SUM(f.price * f.quantity) total_revenue
FROM gold.fact_sales f
LEFT JOIN gold.dim_products p
ON f.product_key = p.product_key
GROUP BY p.category
ORDER BY total_revenue DESC;


-- What is the total revenue generated for each customer?
SELECT 
c.customer_key,
c.first_name,
c.last_name,
SUM(f.price * f.quantity) total_revenue
FROM gold.fact_sales f
LEFT JOIN gold.dim_customers c
ON f.customer_key =c.customer_key
GROUP BY
c.customer_key,
c.first_name,
c.last_name
ORDER BY total_revenue DESC;


--What is the distribution of items sold across countries?
SELECT
c.country,
SUM(f.quantity) total_quantity
FROM gold.fact_sales f
LEFT JOIN gold.dim_customers c
ON f.customer_key = c.customer_key
GROUP BY c.country
ORDER BY total_quantity DESC;


--6: Ranking Analysis
-- Which 5 products generate the highest revenue?
SELECT *
FROM
(
	SELECT 
	p.product_name,
	SUM(f.sales_amount) total_revenue,
	ROW_NUMBER() OVER(ORDER BY SUM(f.sales_amount) DESC) AS rank_products
	FROM gold.fact_sales f
	LEFT JOIN gold.dim_products p
	ON F.product_key = p.product_key
	GROUP BY p.product_name
)t
WHERE rank_products <= 5;


-- what are the 5 worst-performing products in terms of sales?
SELECT *
FROM
(
	SELECT 
	p.product_name,
	SUM(f.sales_amount) total_revenue,
	ROW_NUMBER() OVER(ORDER BY SUM(f.sales_amount)) AS rank_products
	FROM gold.fact_sales f
	LEFT JOIN gold.dim_products p
	ON F.product_key = p.product_key
	GROUP BY p.product_name
)t
WHERE rank_products <= 5;
