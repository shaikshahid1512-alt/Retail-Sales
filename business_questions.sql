
 -- Optional performance indexes
CREATE INDEX idx_order_date ON dbo.cleaned_sales(order_date);
CREATE INDEX idx_customer_id ON dbo.cleaned_sales(customer_id);
CREATE INDEX idx_product_id ON dbo.cleaned_sales(product_id);
CREATE INDEX idx_store_id ON dbo.cleaned_sales(store_id);

//DROP INDEX idx_order_date ON dbo.cleaned_sales;




CREATE VIEW dbo.sales_metrics AS
SELECT
    s.order_id,
    s.order_date,
    s.customer_id,
    s.product_id,
    s.store_id,
    p.product_name,
    p.category,
    CAST(s.quantity AS FLOAT) AS quantity,
    CAST(s.unit_price AS FLOAT) AS unit_price,
    (CAST(s.quantity AS FLOAT) * CAST(s.unit_price AS FLOAT)) AS total_sales,
    (CAST(s.quantity AS FLOAT) * CAST(s.unit_price AS FLOAT)) AS profit
FROM
    dbo.cleaned_sales s
JOIN
    dbo.cleaned_products p ON s.product_id = p.product_id;

	DROP VIEW dbo.sales_metrics;


	EXEC sp_help 'dbo.cleaned_sales';


	SELECT TOP 5 * FROM dbo.cleaned_sales;

	-- See column names in sales
EXEC sp_help 'dbo.cleaned_sales';

-- See column names in products
EXEC sp_help 'dbo.cleaned_products';

-----1.	What is the total revenue generated in the last 12 months? 
SELECT 
    SUM(CAST(total_amount AS DECIMAL(18,2))) AS Total_Revenue_Last_12_Months
FROM 
    dbo.cleaned_sales
WHERE 
    order_date >= DATEADD(YEAR, -1, (SELECT MAX(order_date) FROM dbo.cleaned_sales));

-----2.	Which are the top 5 best-selling products by quantity? 
SELECT TOP 5 
    p.product_id,
    p.product_name,
    SUM(CAST(s.quantity AS INT)) AS total_quantity_sold
FROM 
    dbo.cleaned_sales s
JOIN 
    dbo.cleaned_products p ON s.product_id = p.product_id
GROUP BY 
    p.product_id, p.product_name
ORDER BY 
    total_quantity_sold DESC;

	------3.	How many customers are from each region? 
SELECT 
    region,
    COUNT(*) AS customer_count
FROM 
    dbo.cleaned_customers
GROUP BY 
    region;

---------4.	Which store has the highest profit in the past year? 

SELECT TOP 1 
    s.store_id,
    st.store_name,
    SUM(CAST(s.profit AS FLOAT)) AS total_profit
FROM 
    dbo.cleaned_sales s
JOIN 
    dbo.cleaned_stores st ON s.store_id = st.store_id
WHERE 
    s.store_id LIKE 'S%'  -- optional, to filter valid store_ids
    AND s.order_date >= DATEADD(YEAR, -1, (SELECT MAX(order_date) FROM dbo.cleaned_sales))
GROUP BY 
    s.store_id, st.store_name
ORDER BY 
    total_profit DESC;


	-----------5.	What is the return rate by product category? 
SELECT 
    p.category,
    COUNT(r.return_id) * 1.0 / COUNT(s.order_id) AS return_rate
FROM 
    dbo.cleaned_sales s
JOIN 
    dbo.cleaned_products p ON s.product_id = p.product_id
LEFT JOIN 
    dbo.cleaned_returns r ON s.order_id = r.order_id
GROUP BY 
    p.category;

--------------6.	What is the average revenue per customer by age group? 

;WITH revenue_per_customer AS (
    SELECT 
        c.age_group,
        s.customer_id,
        SUM(CAST(s.total_amount AS FLOAT)) AS total_revenue
    FROM 
        dbo.cleaned_sales s
    JOIN 
        dbo.cleaned_customers c ON s.customer_id = c.customer_id
    GROUP BY 
        c.age_group, s.customer_id
)
SELECT 
    age_group,
    AVG(total_revenue) AS avg_revenue_per_customer
FROM 
    revenue_per_customer
GROUP BY 
    age_group
ORDER BY 
    avg_revenue_per_customer DESC;

------7.	Which sales channel (Online vs In-Store) is more profitable on average? 
SELECT 
    sales_channel,
    AVG(CAST(profit AS FLOAT)) AS avg_profit_per_order
FROM 
    dbo.cleaned_sales
GROUP BY 
    sales_channel
ORDER BY 
    avg_profit_per_order DESC;
-------------8.	How has monthly profit changed over the last 2 years by region?
;WITH region_data AS (
    SELECT 
        FORMAT(CAST(s.order_date AS DATE), 'yyyy-MM') AS order_month,
        COALESCE(st.region, c.region) AS region,
        CAST(s.profit AS FLOAT) AS profit
    FROM 
        dbo.cleaned_sales s
    LEFT JOIN 
        dbo.cleaned_customers c ON s.customer_id = c.customer_id
    LEFT JOIN 
        dbo.cleaned_stores st ON s.store_id = st.store_id
    WHERE 
        s.order_date >= DATEADD(YEAR, -2, (SELECT MAX(order_date) FROM dbo.cleaned_sales))
)
SELECT 
    order_month,
    region,
    SUM(profit) AS total_profit
FROM 
    region_data
GROUP BY 
    order_month, region
ORDER BY 
    order_month, region;

----------- 9.	Identify the top 3 products with the highest return rate in each category. 
WITH product_returns AS (
    SELECT 
        p.category,
        p.product_id,
        p.product_name,
        COUNT(r.return_id) * 1.0 / COUNT(s.order_id) AS return_rate
    FROM 
        dbo.cleaned_sales s
    JOIN 
        dbo.cleaned_products p ON s.product_id = p.product_id
    LEFT JOIN 
        dbo.cleaned_returns r ON s.order_id = r.order_id
    GROUP BY 
        p.category, p.product_id, p.product_name
),
ranked AS (
    SELECT *,
        RANK() OVER (PARTITION BY category ORDER BY return_rate DESC) AS rnk
    FROM product_returns
)
SELECT 
    category,
    product_id,
    product_name,
    return_rate
FROM 
    ranked
WHERE 
    rnk <= 3
ORDER BY 
    category, return_rate DESC;

----------10.	Which 5 customers have contributed the most to total profit, and what is their tenure with the company? 
WITH profits AS (
    SELECT 
        customer_id,
        SUM(CAST(profit AS FLOAT)) AS total_profit
    FROM 
        dbo.cleaned_sales
    GROUP BY 
        customer_id
),
latest_order AS (
    SELECT MAX(CAST(order_date AS DATE)) AS latest_date FROM dbo.cleaned_sales
)
SELECT TOP 5 
    p.customer_id,
    total_profit,
    DATEDIFF(DAY, c.signup_date, lo.latest_date) AS tenure_days
FROM 
    profits p
JOIN 
    dbo.cleaned_customers c ON p.customer_id = c.customer_id
CROSS JOIN 
    latest_order lo
ORDER BY 
    total_profit DESC;

