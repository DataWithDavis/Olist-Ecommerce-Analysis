-- =====================================================================
-- FILE 2 OF 3: CHECK THE DATA
-- Run after 01_setup_and_load.sql. Safe to run any time (only reads data).
-- To run one query: put your cursor inside it and press Ctrl+E Ctrl+E.
-- =====================================================================

USE olist_ecommerce;

-- 1. Did every table load fully?
-- Expected: customers 99441, sellers 3095, products 32951,
--           category_translation 71, orders 99441, order_items 112650,
--           order_payments 103886, order_reviews 99224, geolocation 1000163
SELECT 'customers' AS table_name, COUNT(*) AS total_rows FROM customers
UNION ALL SELECT 'sellers',              COUNT(*) FROM sellers
UNION ALL SELECT 'products',             COUNT(*) FROM products
UNION ALL SELECT 'category_translation', COUNT(*) FROM category_translation
UNION ALL SELECT 'orders',               COUNT(*) FROM orders
UNION ALL SELECT 'order_items',          COUNT(*) FROM order_items
UNION ALL SELECT 'order_payments',       COUNT(*) FROM order_payments
UNION ALL SELECT 'order_reviews',        COUNT(*) FROM order_reviews
UNION ALL SELECT 'geolocation',          COUNT(*) FROM geolocation;

-- 2. How many orders are in each status?
SELECT order_status, COUNT(*) AS total_orders
FROM orders
GROUP BY order_status
ORDER BY total_orders DESC;

-- 3. What dates does the data cover?
SELECT MIN(order_purchase_timestamp) AS first_order,
       MAX(order_purchase_timestamp) AS last_order
FROM orders;

-- 4. How many orders are there each month?
-- Months with very few orders (2016, and Sep/Oct 2018) are incomplete,
-- so we leave them out of growth calculations later.
SELECT DATE_FORMAT(order_purchase_timestamp, '%Y-%m') AS order_month,
       COUNT(*) AS total_orders
FROM orders
GROUP BY order_month
ORDER BY order_month;

-- 5. Missing values in orders
-- (SUM(x IS NULL) counts the rows where x is empty)
SELECT COUNT(*)                                   AS total_rows,
       SUM(order_approved_at IS NULL)             AS missing_approved_date,
       SUM(order_delivered_customer_date IS NULL) AS missing_delivery_date
FROM orders;

-- 6. Missing values in products
SELECT COUNT(*)                           AS total_rows,
       SUM(product_category_name IS NULL) AS missing_category,
       SUM(product_weight_g IS NULL)      AS missing_weight
FROM products;

-- 7. Lowest, highest and average item price
SELECT MIN(price)           AS lowest_price,
       MAX(price)           AS highest_price,
       ROUND(AVG(price), 2) AS average_price
FROM order_items;

-- 8. Some orders have more than one review. How many?
-- (We handle this in question 9 of the analysis file.)
SELECT COUNT(*) AS orders_with_many_reviews
FROM (
    SELECT order_id
    FROM order_reviews
    GROUP BY order_id
    HAVING COUNT(*) > 1
) AS multi;
