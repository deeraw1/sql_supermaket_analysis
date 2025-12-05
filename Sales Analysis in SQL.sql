-- -------------------------------------------------------------------------------------
-- SUPERMARKET DATA ANALYTICS WORKBOOK
--
-- This comprehensive SQL workbook is designed for the Supermarket General Manager (GM)
-- and Data Analyst team. It is structured into two main parts:
--
-- PART 1: Essential Business Reports (Q1-Q14)
-- Focuses on basic operational metrics, including top customer ranking by quantity
-- and spending, product categorization, inventory levels, and total revenue for
-- specified periods.
--
-- PART 2: Advanced Analytics (Q1-Q13)
-- Utilizes advanced SQL features such as Common Table Expressions (CTEs) and Window
-- Functions (LAG, LEAD, RANK) to derive deeper insights into time-series analysis,
-- customer segmentation, churn detection, retention (cohort analysis), and
-- revenue concentration (Pareto principle).
-- -------------------------------------------------------------------------------------


-- ------------------------------------------------------------
-- PART 1: Essential Business Reports (1-15)
-- These queries focus on basic aggregation, ranking, and inventory checks.
-- ------------------------------------------------------------

-- 1. Top 5 customers by total quantity purchased
SELECT customer_id, SUM(quantity) AS total_quantity
FROM sales
GROUP BY customer_id
ORDER BY total_quantity DESC
LIMIT 5;

-- 2. Top 5 customers by quantity, including customer name
SELECT c.customer_name, SUM(s.quantity) AS total_quantity
FROM sales s
JOIN customers c ON s.customer_id = c.customer_id
GROUP BY c.customer_name
ORDER BY total_quantity DESC
LIMIT 5;

-- 3. Top 5 customers by total spending
SELECT s.customer_id, SUM(s.quantity * p.price) AS total_spending
FROM sales s
JOIN products p ON s.product_id = p.product_id
GROUP BY s.customer_id
ORDER BY total_spending DESC
LIMIT 5;

-- 4. Average amount spent per transaction per customer
-- This provides the average transaction value (ATV) for each customer.
SELECT s.customer_id, ROUND(AVG(s.quantity * p.price), 2) AS avg_spend
FROM sales s
JOIN products p ON s.product_id = p.product_id
GROUP BY s.customer_id
ORDER BY avg_spend;

-- 5. Total customers who purchased in the last quarter (PostgreSQL/SQL style date functions)
SELECT COUNT(DISTINCT customer_id) AS total_customers_last_quarter
FROM sales
WHERE sale_date >= DATE_TRUNC('quarter', CURRENT_DATE) - INTERVAL '3 months'
  AND sale_date < DATE_TRUNC('quarter', CURRENT_DATE);

-- 6. List all product categories
SELECT DISTINCT category
FROM products;

-- 7. Count products in each category
SELECT category, COUNT(*) AS product_count
FROM products
GROUP BY category;

-- 8. Product with the highest price
SELECT product_name, price
FROM products
ORDER BY price DESC
LIMIT 1;

-- 9. Total revenue in the last fiscal year (assuming fiscal year = calendar year)
SELECT SUM(p.price * s.quantity) AS total_revenue_last_year
FROM sales s
JOIN products p ON s.product_id = p.product_id
WHERE sale_date >= DATE_TRUNC('year', CURRENT_DATE) - INTERVAL '1 year'
  AND sale_date < DATE_TRUNC('year', CURRENT_DATE);

-- 10. Month with the highest revenue
SELECT EXTRACT(MONTH FROM s.sale_date) AS month_number,
       SUM(s.quantity * p.price) AS total_revenue
FROM sales s
JOIN products p ON s.product_id = p.product_id
GROUP BY month_number
ORDER BY total_revenue DESC
LIMIT 1;

-- 11. Highest-selling product for each month (using DISTINCT ON for efficiency)
SELECT DISTINCT ON (DATE_TRUNC('month', sale_date))
       DATE_TRUNC('month', sale_date) AS sale_month,
       s.product_id,
       SUM(quantity) AS total_quantity_sold
FROM sales s
GROUP BY 1, s.product_id
ORDER BY sale_month, total_quantity_sold DESC;

-- 12. Products with low stock (<10)
SELECT product_name, stock_level
FROM products
WHERE stock_level < 10
ORDER BY stock_level ASC;

-- 13. Total inventory value per product (Cost of Goods Sold proxy)
SELECT product_id, price * stock_level AS inventory_value
FROM products
ORDER BY inventory_value DESC;

-- 14. Product turnover rate (CTE version: Avg Sold / Avg Stock)
-- Calculates the rate at which stock is sold relative to the stock level over the period.
WITH product_metrics AS (
    SELECT
        s.product_id,
        AVG(s.quantity) AS avg_daily_sales,
        AVG(p.stock_level) AS avg_stock_level
    FROM sales s
    JOIN products p ON s.product_id = p.product_id
    GROUP BY s.product_id
    HAVING AVG(p.stock_level) > 0
)
SELECT product_id,
       avg_daily_sales,
       avg_stock_level,
       avg_daily_sales / avg_stock_level AS turnover_rate
FROM product_metrics
ORDER BY turnover_rate DESC
LIMIT 5;


-- ------------------------------------------------------------
-- PART 2: Advanced Analytics (CTEs, Subqueries, Window Functions, etc.)
-- These queries provide deeper insights into trends, rankings, and customer segmentation.
-- ------------------------------------------------------------

-- 1. Identify churned customers (no purchases in 60+ days)
WITH last_purchase AS (
    SELECT
        customer_id,
        MAX(sale_date) AS last_sale
    FROM sales
    GROUP BY customer_id
)
SELECT
    c.customer_name,
    l.last_sale,
    (CURRENT_DATE - l.last_sale) AS days_inactive
FROM last_purchase l
JOIN customers c USING (customer_id)
WHERE (CURRENT_DATE - l.last_sale) > 60 -- Churn threshold
ORDER BY days_inactive DESC;


-- 2. Rank customers by lifetime revenue (ROW_NUMBER, RANK, DENSE_RANK)
-- Shows different ranking behaviors (ROW_NUMBER is sequential, RANK skips numbers on ties, DENSE_RANK does not).
SELECT
    c.customer_name,
    SUM(s.quantity * p.price) AS total_revenue,
    ROW_NUMBER() OVER (ORDER BY SUM(s.quantity * p.price) DESC) AS row_num,
    RANK() OVER (ORDER BY SUM(s.quantity * p.price) DESC) AS revenue_rank,
    DENSE_RANK() OVER (ORDER BY SUM(s.quantity * p.price) DESC) AS dense_revenue_rank
FROM sales s
JOIN products p USING (product_id)
JOIN customers c USING (customer_id)
GROUP BY c.customer_name
ORDER BY total_revenue DESC;


-- 3. Month-to-month revenue analysis (LAG + growth %)
-- Uses the LAG window function to pull the previous month's revenue onto the current month's row.
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', sale_date) AS month,
        SUM(s.quantity * p.price) AS revenue
    FROM sales s
    JOIN products p USING (product_id)
    GROUP BY month
)
SELECT
    month,
    revenue,
    LAG(revenue) OVER (ORDER BY month) AS previous_revenue,
    ROUND(
        (revenue - LAG(revenue) OVER (ORDER BY month))
        / NULLIF(LAG(revenue) OVER (ORDER BY month), 0) * 100,
        2
    ) AS growth_percentage -- Calculates (Current - Previous) / Previous * 100
FROM monthly
ORDER BY month;


-- 4. Smooth revenue with a rolling 3-month average
-- The ROWS BETWEEN clause calculates the average revenue over the current month and the two preceding months.
WITH monthly AS (
    SELECT
        DATE_TRUNC('month', sale_date) AS month,
        SUM(s.quantity * p.price) AS revenue
    FROM sales s
    JOIN products p USING (product_id)
    GROUP BY month
)
SELECT
    month,
    revenue,
    ROUND(
        AVG(revenue) OVER (
            ORDER BY month
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW -- Average of the last 3 months
        ), 2
    ) AS rolling_3_month_avg
FROM monthly
ORDER BY month;


-- 5. Contribution Analysis: Percentage of total revenue
-- Uses a CTE to get category revenue and a CROSS JOIN (or another CTE) to get the total sum for percentage calculation.
WITH category_revenue AS (
    SELECT
        p.category,
        SUM(s.quantity * p.price) AS category_rev
    FROM sales s
    JOIN products p USING (product_id)
    GROUP BY p.category
),
total AS (
    SELECT SUM(category_rev) AS total_rev
    FROM category_revenue
)
SELECT
    cr.category,
    cr.category_rev,
    ROUND(cr.category_rev / t.total_rev * 100, 2) AS pct_of_total_revenue
FROM category_revenue cr
CROSS JOIN total t -- CROSS JOIN is efficient here as 'total' is a single row
ORDER BY cr.category_rev DESC;


-- 7. Top 3 products by revenue per month (Using ROW_NUMBER)
-- Partitions by month and ranks products within each month based on revenue.
WITH monthly_product_revenue AS (
    SELECT
        DATE_TRUNC('month', sale_date) AS month,
        product_id,
        SUM(quantity * price) AS revenue
    FROM sales s
    JOIN products p USING (product_id)
    GROUP BY month, product_id
),
ranked_products AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY month ORDER BY revenue DESC) AS rn
    FROM monthly_product_revenue
)
SELECT month, product_id, revenue
FROM ranked_products
WHERE rn <= 3 -- Filters to keep only the top 3 per month
ORDER BY month, revenue DESC;


-- 8. Flag customers who increased spending >20% month-over-month
-- Uses LAG partitioned by customer to compare current month's revenue to their previous month's revenue.
SELECT customer_id,
       month,
       revenue,
       LAG(revenue) OVER (PARTITION BY customer_id ORDER BY month) AS prev_month,
       CASE
           WHEN revenue > 1.2 * LAG(revenue) OVER (PARTITION BY customer_id ORDER BY month)
           THEN 'Increase >20%'
           ELSE 'Normal'
       END AS revenue_flag
FROM ( -- Subquery/CTE to calculate monthly revenue per customer
    SELECT customer_id,
           DATE_TRUNC('month', sale_date) AS month,
           SUM(quantity * price) AS revenue
    FROM sales s
    JOIN products p USING (product_id)
    GROUP BY customer_id, month
) AS monthly_revenue
ORDER BY customer_id, month;

-- 9. 6-month rolling average revenue per product category
-- Applies the rolling average calculation (similar to Q4) but PARTITIONED by category.
WITH category_monthly AS (
    SELECT p.category,
           DATE_TRUNC('month', sale_date) AS month,
           SUM(s.quantity * p.price) AS revenue
    FROM sales s
    JOIN products p USING (product_id)
    GROUP BY p.category, month
)
SELECT category, month, revenue,
       ROUND(
           AVG(revenue) OVER (
               PARTITION BY category -- Reset average calculation for each new category
               ORDER BY month
               ROWS BETWEEN 5 PRECEDING AND CURRENT ROW -- Average of the last 6 months
           ), 2
       ) AS rolling_6_month_avg
FROM category_monthly
ORDER BY category, month;


-- 10. Detect customers who churned and then reactivated within 90 days
-- Uses the LEAD window function to find the date of the customer's *next* purchase.
WITH customer_activity AS (
    SELECT customer_id,
           sale_date,
           LEAD(sale_date) OVER (PARTITION BY customer_id ORDER BY sale_date) AS next_purchase
    FROM sales
)
SELECT customer_id, sale_date, next_purchase,
       CASE
           WHEN next_purchase IS NULL THEN 'Churned (No purchase since this date)'
           WHEN (next_purchase - sale_date) > INTERVAL '90 days' THEN 'Dormant (Reactivated after 90 days or not yet)'
           WHEN (next_purchase - sale_date) <= INTERVAL '90 days' THEN 'Active/Reactivated within 90 days'
           ELSE 'Status Undefined'
       END AS status
FROM customer_activity
ORDER BY customer_id, sale_date;

-- 11. Build a cohort retention table (first purchase month vs activity)
-- A fundamental query for analyzing customer stickiness.
WITH first_purchase AS (
    SELECT customer_id,
           MIN(sale_date) AS first_purchase_date
    FROM sales
    GROUP BY customer_id
),
cohort_activity AS (
    SELECT fp.customer_id,
           DATE_TRUNC('month', fp.first_purchase_date) AS cohort_month,
           DATE_TRUNC('month', s.sale_date) AS activity_month
    FROM first_purchase fp
    JOIN sales s USING (customer_id)
)
SELECT cohort_month, activity_month, COUNT(DISTINCT customer_id) AS active_customers
FROM cohort_activity
GROUP BY cohort_month, activity_month
ORDER BY cohort_month, activity_month; --

-- 12. Products never sold in last 12 months (Using NOT IN)
SELECT product_id, product_name
FROM products
WHERE product_id NOT IN (
    SELECT DISTINCT product_id
    FROM sales
    WHERE sale_date >= CURRENT_DATE - INTERVAL '12 months'
);

-- 13. Customers contributing to 80% of revenue (Pareto Analysis)
-- Calculates the cumulative running total of revenue to identify the top N customers responsible for 80% of the total.
WITH customer_revenue AS (
    SELECT c.customer_id,
           SUM(s.quantity * p.price) AS revenue
    FROM sales s
    JOIN products p USING (product_id)
    JOIN customers c USING (customer_id)
    GROUP BY c.customer_id
),
ranked AS (
    SELECT *,
           SUM(revenue) OVER (ORDER BY revenue DESC ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS running_total,
           SUM(revenue) OVER () AS total_revenue
    FROM customer_revenue
)
SELECT customer_id, revenue,
       ROUND(running_total / total_revenue * 100, 2) AS cumulative_pct
FROM ranked
WHERE running_total / total_revenue <= 80 -- Filters for the 80% cutoff
ORDER BY revenue DESC;