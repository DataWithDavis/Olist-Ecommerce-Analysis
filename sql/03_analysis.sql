-- =====================================================================
-- FILE 3 OF 3: BUSINESS QUESTIONS
-- Safe to run any time (only reads data).
-- To run one query: put your cursor inside it and press Ctrl+E Ctrl+E.
--
-- Revenue rule used in this file:
--   "Revenue" = price of the items in DELIVERED orders only.
--   (Cancelled or unavailable orders never earned money.)
--   Q7 and Q14 are the only exceptions, and they say why.
--
-- "Late" rule used in this file:
--   An order is late only if it arrived on a LATER DAY than promised.
--     late = DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0
--   Why not just "delivered > estimated"? The promised date is stored
--   as midnight (2017-10-18 00:00:00), but the delivery time has hours
--   (2017-10-18 14:00:00). So a parcel that arrived ON the promised day
--   would wrongly count as late. That was 1,292 orders.
--   DATEDIFF only looks at the day, not the hours, so it fixes this.
-- =====================================================================

USE olist_ecommerce;


-- ---------------------------------------------------------------------
-- Q1. What are the main business numbers?
-- ---------------------------------------------------------------------

-- Q1a. Revenue, orders and average order value (delivered orders)
-- We only use order_items here, not order_payments. Joining both
-- tables together would count the same money more than once.
SELECT COUNT(DISTINCT o.order_id)                           AS total_orders,
       ROUND(SUM(oi.price), 2)                              AS total_revenue,
       ROUND(SUM(oi.price) / COUNT(DISTINCT o.order_id), 2) AS average_order_value
FROM orders AS o
JOIN order_items AS oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered';

-- Q1b. How many real customers bought something?
SELECT COUNT(DISTINCT c.customer_unique_id) AS total_customers
FROM orders AS o
JOIN customers AS c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered';


-- ---------------------------------------------------------------------
-- Q2. How does revenue change month by month?
-- ---------------------------------------------------------------------
SELECT DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
       COUNT(DISTINCT o.order_id) AS total_orders,
       ROUND(SUM(oi.price), 2)    AS revenue
FROM orders AS o
JOIN order_items AS oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY order_month
ORDER BY order_month;


-- ---------------------------------------------------------------------
-- Q3. Month-over-month growth
-- LAG() looks at the row before, so we can compare with last month.
-- We use Jan 2017 to Aug 2018 because the other months are incomplete.
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS order_month,
           SUM(oi.price) AS revenue
    FROM orders AS o
    JOIN order_items AS oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_purchase_timestamp >= '2017-01-01'
      AND o.order_purchase_timestamp <  '2018-09-01'
    GROUP BY order_month
)
SELECT order_month,
       ROUND(revenue, 2) AS revenue,
       ROUND(LAG(revenue) OVER (ORDER BY order_month), 2) AS last_month_revenue,
       ROUND((revenue - LAG(revenue) OVER (ORDER BY order_month)) * 100
             / LAG(revenue) OVER (ORDER BY order_month), 1) AS growth_percent
FROM monthly
ORDER BY order_month;


-- ---------------------------------------------------------------------
-- Q4. Top 10 product categories by revenue
-- LEFT JOIN keeps products that have no English name (shown as 'unknown').
-- ---------------------------------------------------------------------
SELECT COALESCE(ct.product_category_name_english, 'unknown') AS category,
       COUNT(DISTINCT o.order_id) AS total_orders,
       ROUND(SUM(oi.price), 2)    AS revenue
FROM orders AS o
JOIN order_items AS oi ON o.order_id = oi.order_id
JOIN products AS p     ON oi.product_id = p.product_id
LEFT JOIN category_translation AS ct
                       ON p.product_category_name = ct.product_category_name
WHERE o.order_status = 'delivered'
GROUP BY category
ORDER BY revenue DESC
LIMIT 10;


-- ---------------------------------------------------------------------
-- Q5. Top 10 sellers by revenue
-- ---------------------------------------------------------------------
SELECT s.seller_id,
       s.seller_city,
       s.seller_state,
       COUNT(DISTINCT o.order_id) AS total_orders,
       ROUND(SUM(oi.price), 2)    AS revenue
FROM orders AS o
JOIN order_items AS oi ON o.order_id = oi.order_id
JOIN sellers AS s      ON oi.seller_id = s.seller_id
WHERE o.order_status = 'delivered'
GROUP BY s.seller_id, s.seller_city, s.seller_state
ORDER BY revenue DESC
LIMIT 10;


-- ---------------------------------------------------------------------
-- Q6. Which states buy the most?
-- ---------------------------------------------------------------------
SELECT c.customer_state,
       COUNT(DISTINCT c.customer_unique_id) AS total_customers,
       COUNT(DISTINCT o.order_id)           AS total_orders,
       ROUND(SUM(oi.price), 2)              AS revenue
FROM orders AS o
JOIN customers AS c    ON o.customer_id = c.customer_id
JOIN order_items AS oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- Q7. How do customers pay?
-- EXCEPTION to the revenue rule: here we look at ALL payments, because
-- the question is about how people pay, not how much we earned.
-- payment_value includes shipping, so it is bigger than "revenue".
-- ---------------------------------------------------------------------
SELECT payment_type,
       COUNT(DISTINCT order_id)            AS total_orders,
       ROUND(SUM(payment_value), 2)        AS total_paid,
       ROUND(AVG(payment_installments), 1) AS avg_installments
FROM order_payments
GROUP BY payment_type
ORDER BY total_paid DESC;


-- ---------------------------------------------------------------------
-- Q8. How long does delivery take, and how many orders arrive late?
-- DATEDIFF(a, b) = number of days from b to a.
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS delivered_orders,
       ROUND(AVG(DATEDIFF(order_delivered_customer_date, order_purchase_timestamp)), 1)
           AS avg_delivery_days,
       SUM(DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0)
           AS late_orders,
       ROUND(SUM(DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0)
             * 100 / COUNT(*), 1) AS late_percent
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL;


-- ---------------------------------------------------------------------
-- Q9. Do late deliveries get worse reviews?   <-- key insight
-- Some orders have 2 or more reviews. So first we take the average
-- score for each order (step 1), then compare late vs on time (step 2).
-- This way every order counts only once.
-- ---------------------------------------------------------------------
WITH order_scores AS (                      -- step 1: one score per order
    SELECT order_id,
           AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
)
SELECT CASE                                 -- step 2: late vs on time
           WHEN DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) <= 0
           THEN 'On time'
           ELSE 'Late'
       END AS delivery_status,
       COUNT(*)                                     AS total_orders,
       ROUND(AVG(s.score), 2)                       AS avg_review_score,
       ROUND(SUM(s.score <= 2) * 100 / COUNT(*), 1) AS bad_review_percent
FROM orders AS o
JOIN order_scores AS s ON o.order_id = s.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY delivery_status;


-- ---------------------------------------------------------------------
-- Q10. Review score distribution (1 = worst, 5 = best)
-- Same rules as the rest of the file: delivered orders only, and one
-- score per order (the AVG, like Q9). ROUND turns an average like 4.5
-- back into a whole star.
-- ---------------------------------------------------------------------
WITH order_scores AS (
    SELECT r.order_id,
           ROUND(AVG(r.review_score)) AS score
    FROM order_reviews AS r
    JOIN orders AS o ON r.order_id = o.order_id
    WHERE o.order_status = 'delivered'
    GROUP BY r.order_id
)
SELECT score AS review_score,
       COUNT(*) AS total_orders,
       ROUND(COUNT(*) * 100 / SUM(COUNT(*)) OVER (), 1) AS percent
FROM order_scores
GROUP BY score
ORDER BY score DESC;


-- ---------------------------------------------------------------------
-- Q11. How many customers come back and buy again?
-- Step 1 (inside the brackets): count orders per real customer.
-- Step 2: group customers into "one-time" and "repeat".
-- SUM(COUNT(*)) OVER () = the total of all groups, used for the percent.
-- ---------------------------------------------------------------------
SELECT CASE WHEN order_count = 1 THEN 'One-time customer'
            ELSE 'Repeat customer'
       END AS customer_type,
       COUNT(*) AS total_customers,
       ROUND(COUNT(*) * 100 / SUM(COUNT(*)) OVER (), 2) AS percent
FROM (
    SELECT c.customer_unique_id,
           COUNT(DISTINCT o.order_id) AS order_count
    FROM orders AS o
    JOIN customers AS c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
) AS customer_orders
GROUP BY customer_type;


-- ---------------------------------------------------------------------
-- Q12. Top 10 customers by money spent
-- ---------------------------------------------------------------------
SELECT c.customer_unique_id,
       COUNT(DISTINCT o.order_id) AS total_orders,
       ROUND(SUM(oi.price), 2)    AS total_spent
FROM orders AS o
JOIN customers AS c    ON o.customer_id = c.customer_id
JOIN order_items AS oi ON o.order_id = oi.order_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id
ORDER BY total_spent DESC
LIMIT 10;


-- ---------------------------------------------------------------------
-- Q13. Best-selling product in each category
-- RANK() numbers the products inside each category: 1 = best.
-- ---------------------------------------------------------------------
WITH product_revenue AS (
    SELECT COALESCE(ct.product_category_name_english, 'unknown') AS category,
           oi.product_id,
           SUM(oi.price) AS revenue
    FROM orders AS o
    JOIN order_items AS oi ON o.order_id = oi.order_id
    JOIN products AS p     ON oi.product_id = p.product_id
    LEFT JOIN category_translation AS ct
                           ON p.product_category_name = ct.product_category_name
    WHERE o.order_status = 'delivered'
    GROUP BY category, oi.product_id
),
ranked AS (
    SELECT category,
           product_id,
           revenue,
           RANK() OVER (PARTITION BY category ORDER BY revenue DESC) AS product_rank
    FROM product_revenue
)
SELECT category, product_id, ROUND(revenue, 2) AS revenue
FROM ranked
WHERE product_rank = 1
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- Q14. Is shipping more expensive for heavy products?
-- EXCEPTION to the revenue rule: we use ALL order items, because the
-- shipping price is set when the item is sold, delivered or not.
-- ---------------------------------------------------------------------
SELECT CASE
           WHEN p.product_weight_g < 1000  THEN '1. under 1 kg'
           WHEN p.product_weight_g < 5000  THEN '2. 1-5 kg'
           WHEN p.product_weight_g < 10000 THEN '3. 5-10 kg'
           ELSE                                 '4. over 10 kg'
       END AS weight_group,
       COUNT(*)                        AS total_items,
       ROUND(AVG(oi.price), 2)         AS avg_price,
       ROUND(AVG(oi.freight_value), 2) AS avg_shipping_cost
FROM order_items AS oi
JOIN products AS p ON oi.product_id = p.product_id
WHERE p.product_weight_g IS NOT NULL
GROUP BY weight_group
ORDER BY weight_group;


-- ---------------------------------------------------------------------
-- Q15. Map data: where are the customers? (uses the geolocation table)
-- Step 1: the middle point (average latitude/longitude) of each state.
-- Step 2: delivered orders and average delivery days per state.
-- Step 3: join them. Put the result in a map chart (Power BI / Tableau).
-- ---------------------------------------------------------------------
WITH state_location AS (                    -- step 1
    SELECT geolocation_state AS state,
           ROUND(AVG(geolocation_lat), 4) AS latitude,
           ROUND(AVG(geolocation_lng), 4) AS longitude
    FROM geolocation
    GROUP BY geolocation_state
),
state_orders AS (                           -- step 2
    SELECT c.customer_state AS state,
           COUNT(*) AS total_orders,
           ROUND(AVG(DATEDIFF(o.order_delivered_customer_date,
                              o.order_purchase_timestamp)), 1) AS avg_delivery_days
    FROM orders AS o
    JOIN customers AS c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
    GROUP BY c.customer_state
)
SELECT so.state,                            -- step 3
       sl.latitude,
       sl.longitude,
       so.total_orders,
       so.avg_delivery_days
FROM state_orders AS so
JOIN state_location AS sl ON so.state = sl.state
ORDER BY so.avg_delivery_days DESC;


-- ---------------------------------------------------------------------
-- Q16. Which sellers deliver late most often?
-- Step 1: one row per order + seller (an order with 3 items from the
--         same seller should count once, not 3 times). DISTINCT does that.
-- Step 2: count orders and late orders per seller.
-- We only keep sellers with 50+ orders. A seller with 2 orders and
-- 1 late one is "50% late", but that tells us nothing.
-- ---------------------------------------------------------------------
WITH seller_orders AS (                     -- step 1
    SELECT DISTINCT
           oi.seller_id,
           o.order_id,
           DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) > 0 AS is_late
    FROM orders AS o
    JOIN order_items AS oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT seller_id,                           -- step 2
       COUNT(*)                          AS total_orders,
       SUM(is_late)                      AS late_orders,
       ROUND(SUM(is_late) * 100 / COUNT(*), 1) AS late_percent
FROM seller_orders
GROUP BY seller_id
HAVING COUNT(*) >= 50
ORDER BY late_percent DESC
LIMIT 10;

-- Q16b. Are the "bad" sellers the main cause of late deliveries?
-- A "bad" seller here = 50+ orders and more than 15% of them late
-- (more than double the normal 7% late rate).
WITH seller_orders AS (
    SELECT DISTINCT
           oi.seller_id,
           o.order_id,
           DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) > 0 AS is_late
    FROM orders AS o
    JOIN order_items AS oi ON o.order_id = oi.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
seller_stats AS (
    SELECT seller_id,
           COUNT(*)     AS total_orders,
           SUM(is_late) AS late_orders
    FROM seller_orders
    GROUP BY seller_id
)
SELECT SUM(total_orders >= 50 AND late_orders * 100 / total_orders > 15) AS bad_sellers,
       ROUND(SUM(CASE WHEN total_orders >= 50 AND late_orders * 100 / total_orders > 15
                      THEN late_orders ELSE 0 END)
             * 100 / SUM(late_orders), 1) AS percent_of_all_late_orders
FROM seller_stats;


-- ---------------------------------------------------------------------
-- Q17. If we promise a longer delivery time, do reviews get better?
-- We only look at orders that arrived ON TIME, so lateness is not
-- mixing into the result.
-- promised_days = days from purchase to the date we promised.
-- ---------------------------------------------------------------------
WITH order_scores AS (
    SELECT order_id,
           AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
),
on_time_orders AS (
    SELECT order_id,
           DATEDIFF(order_estimated_delivery_date, order_purchase_timestamp) AS promised_days
    FROM orders
    WHERE order_status = 'delivered'
      AND order_delivered_customer_date IS NOT NULL
      AND DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) <= 0
)
SELECT CASE
           WHEN t.promised_days < 15 THEN '1. under 15 days'
           WHEN t.promised_days < 25 THEN '2. 15-24 days'
           WHEN t.promised_days < 35 THEN '3. 25-34 days'
           ELSE                           '4. 35+ days'
       END AS promised_time,
       COUNT(*)                                     AS total_orders,
       ROUND(AVG(s.score), 2)                       AS avg_review_score,
       ROUND(SUM(s.score <= 2) * 100 / COUNT(*), 1) AS bad_review_percent
FROM on_time_orders AS t
JOIN order_scores AS s ON t.order_id = s.order_id
GROUP BY promised_time
ORDER BY promised_time;


-- ---------------------------------------------------------------------
-- Q18. Do customers come back? (grouped by the month they first bought)
-- This is called a "cohort" analysis.
-- Step 1: for each real customer, find their first order date and
--         how many orders they made in total.
-- Step 2: group customers by first-order month and count how many
--         came back for a 2nd order.
-- Careful: customers who joined late (2018) had less time to come back,
-- so their percent is naturally lower.
-- ---------------------------------------------------------------------
WITH customer_history AS (                  -- step 1
    SELECT c.customer_unique_id,
           MIN(o.order_purchase_timestamp) AS first_order_date,
           COUNT(DISTINCT o.order_id)      AS total_orders
    FROM orders AS o
    JOIN customers AS c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
    GROUP BY c.customer_unique_id
)
SELECT DATE_FORMAT(first_order_date, '%Y-%m')      AS first_month,   -- step 2
       COUNT(*)                                    AS new_customers,
       SUM(total_orders > 1)                       AS came_back,
       ROUND(SUM(total_orders > 1) * 100 / COUNT(*), 1) AS came_back_percent
FROM customer_history
WHERE first_order_date >= '2017-01-01'
  AND first_order_date <  '2018-09-01'
GROUP BY first_month
ORDER BY first_month;


-- ---------------------------------------------------------------------
-- Q19. What if we cut late deliveries in half?
-- How many bad reviews (1-2 stars) would we avoid?
--
-- The idea: if half of the late orders arrived on time instead, those
-- orders would get bad reviews at the on-time rate, not the late rate.
--   avoided bad reviews = (late orders / 2) x (late bad rate - on-time bad rate)
--
-- Step 1: one score per order (same as Q9)
-- Step 2: mark each order as late or on time
-- Step 3: work out the bad review rates
-- Step 4: do the "what if" maths
-- ---------------------------------------------------------------------
WITH order_scores AS (                      -- step 1
    SELECT order_id,
           AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
),
order_status AS (                           -- step 2
    SELECT o.order_id,
           s.score,
           DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) > 0 AS is_late
    FROM orders AS o
    JOIN order_scores AS s ON o.order_id = s.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
),
rates AS (                                  -- step 3
    -- AVG of a TRUE/FALSE (1/0) column = the share of rows that are TRUE.
    -- The CASE gives NULL for the other group, and AVG skips NULLs.
    SELECT SUM(is_late)                                  AS late_orders,
           SUM(score <= 2)                               AS bad_reviews_now,
           AVG(CASE WHEN is_late = 1 THEN score <= 2 END) AS late_bad_rate,
           AVG(CASE WHEN is_late = 0 THEN score <= 2 END) AS on_time_bad_rate
    FROM order_status
)
SELECT late_orders,                         -- step 4
       bad_reviews_now,
       ROUND(late_bad_rate * 100, 1)    AS late_bad_percent,
       ROUND(on_time_bad_rate * 100, 1) AS on_time_bad_percent,
       ROUND(late_orders / 2 * (late_bad_rate - on_time_bad_rate)) AS bad_reviews_avoided,
       ROUND(late_orders / 2 * (late_bad_rate - on_time_bad_rate) * 100
             / bad_reviews_now, 1) AS percent_fewer_bad_reviews
FROM rates;


-- ---------------------------------------------------------------------
-- Q20. Is it really lateness, or just distance?
-- The worry: far-away states get more late orders AND might give worse
-- reviews for other reasons (slow delivery in general, fewer sellers...).
-- If so, Q9 could be blaming lateness for something distance did.
--
-- The test: compare late vs on time INSIDE each state. Inside one
-- state the distance is about the same for everyone, so if late orders
-- still score much lower there, the drop comes from being late.
--
-- Step 1: one score per order (same as Q9)
-- Step 2: per state, the average score of on-time and of late orders
-- We only show states with 20+ late orders. With fewer, one angry
-- customer can move the average a lot.
-- ---------------------------------------------------------------------
WITH order_scores AS (                      -- step 1
    SELECT order_id,
           AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
),
state_orders AS (
    SELECT c.customer_state,
           s.score,
           DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) > 0 AS is_late
    FROM orders AS o
    JOIN customers AS c    ON o.customer_id = c.customer_id
    JOIN order_scores AS s ON o.order_id = s.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT customer_state,                      -- step 2
       SUM(is_late)                                           AS late_orders,
       ROUND(AVG(CASE WHEN is_late = 0 THEN score END), 2)    AS on_time_score,
       ROUND(AVG(CASE WHEN is_late = 1 THEN score END), 2)    AS late_score,
       ROUND(AVG(CASE WHEN is_late = 0 THEN score END)
             - AVG(CASE WHEN is_late = 1 THEN score END), 2)  AS gap_in_stars
FROM state_orders
GROUP BY customer_state
HAVING SUM(is_late) >= 20
ORDER BY late_orders DESC;
-- Result: in every one of these states, late orders score 1.5 to 2.6
-- stars lower. So distance doesn't explain it: lateness does.


-- ---------------------------------------------------------------------
-- Q21. Does a late first order stop customers from coming back?
-- This joins the two big findings: late deliveries (Q9) and almost
-- nobody returning (Q11).
--
-- Step 1: every delivered order, with the real customer (customer_unique_id)
-- Step 2: number each customer's orders by date. ROW_NUMBER() = 1 is
--         their FIRST order.
-- Step 3: keep first orders from 2017, so every customer had at least
--         8 months to come back (the data ends in Aug 2018).
-- Step 4: a customer "came back" if they ordered again AFTER the first
--         order arrived. (An order placed before the parcel arrived
--         can't have been affected by it arriving late.)
-- Step 5: compare the comeback rate after a late vs an on-time first order.
-- ---------------------------------------------------------------------
WITH delivered AS (                         -- step 1
    SELECT c.customer_unique_id,
           o.order_id,
           o.order_purchase_timestamp,
           o.order_delivered_customer_date,
           o.order_estimated_delivery_date
    FROM orders AS o
    JOIN customers AS c ON o.customer_id = c.customer_id
    WHERE o.order_status = 'delivered'
),
numbered AS (                               -- step 2
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY customer_unique_id
                              ORDER BY order_purchase_timestamp) AS order_number
    FROM delivered
),
first_orders AS (                           -- step 3
    SELECT customer_unique_id,
           order_delivered_customer_date AS first_delivered,
           DATEDIFF(order_delivered_customer_date, order_estimated_delivery_date) > 0 AS first_was_late
    FROM numbered
    WHERE order_number = 1
      AND order_delivered_customer_date IS NOT NULL
      AND order_purchase_timestamp >= '2017-01-01'
      AND order_purchase_timestamp <  '2018-01-01'
),
came_back AS (                              -- step 4
    SELECT DISTINCT f.customer_unique_id
    FROM first_orders AS f
    JOIN delivered AS d ON d.customer_unique_id = f.customer_unique_id
    WHERE d.order_purchase_timestamp > f.first_delivered
)
SELECT CASE WHEN f.first_was_late = 1 THEN 'First order late'   -- step 5
            ELSE 'First order on time'
       END AS first_order,
       COUNT(*)                     AS customers,
       COUNT(cb.customer_unique_id) AS came_back,
       ROUND(COUNT(cb.customer_unique_id) * 100 / COUNT(*), 2) AS came_back_percent
FROM first_orders AS f
LEFT JOIN came_back AS cb ON f.customer_unique_id = cb.customer_unique_id
GROUP BY first_order
ORDER BY first_order DESC;
-- Result: on time 2.92% came back (1,159 of 39,743), late 1.76% (42 of 2,386).
-- A late first order means about 40% fewer returning customers.
-- (A chi-square test on these counts gives p = 0.001, so it isn't luck.)
