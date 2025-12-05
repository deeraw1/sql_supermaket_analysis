# sql_supermaket_analysis

Supermarket Data Analytics Workbook

This repository contains a comprehensive SQL analysis workbook designed to extract key business intelligence from a simulated supermarket sales dataset. The project demonstrates proficiency in standard reporting, advanced time-series analysis, and customer segmentation techniques using modern SQL features.

Project Goal

To provide the General Manager (GM) and Data Analyst team with actionable insights derived from customer, sales, and product data, covering operational efficiency, financial performance, and customer lifetime value.

Data Schema

The queries rely on the following relational tables:


sales

sale_id, customer_id, product_id, quantity, sale_date

Records of every purchase transaction.

products

product_id, product_name, category, price, stock_level

Product master data and inventory status.

customers

customer_id, customer_name, email

Customer information.


Workbook Structure

The analysis is divided into two parts, showcased in the supermarket_analysis.sql file:

Part 1: Essential Business Reports (Q1-Q14)

Focuses on daily and periodic metrics:

Customer Ranking: Identifying top customers by spending and quantity.

Inventory Management: Calculating inventory value and identifying low-stock products.

Revenue Tracking: Total revenue for the last year and highest-revenue month.

Part 2: Advanced Analytics & Business Intelligence (Q1-Q13)

Demonstrates complex query construction using Window Functions and CTEs:

Time-Series Analysis: Calculating Month-over-Month growth and 3/6-month rolling averages (LAG, AVG over window).

Customer Segmentation: Identifying churned/reactivated customers and performing Cohort Retention Analysis.

Revenue Contribution: Using the Pareto Principle (80/20 rule) to find the customers driving 80% of total revenue.

Ranking: Using ROW_NUMBER(), RANK(), and DENSE_RANK() for accurate customer lifetime value ranking.
