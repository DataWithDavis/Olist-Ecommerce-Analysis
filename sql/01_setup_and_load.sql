-- =====================================================================
-- FILE 1 OF 3: CREATE THE DATABASE, TABLES, AND LOAD THE CSV FILES
-- Run this file ONCE. Running it again deletes the tables and reloads them.
--
-- Server: MySQL on localhost, port 3307 (SQLTools connection "olist")
--
-- BEFORE YOU RUN:
--   1. Change the folder path in every LOAD DATA line below to the folder
--      where YOUR csv files are. (MySQL does not allow a variable here,
--      so the path must be typed out each time.)
--   2. Log in as root (or another admin user). "SET GLOBAL" needs admin rights.
--   3. If SQLTools says "Loading local data is disabled", run this file in
--      MySQL Workbench instead (connected to port 3307).
-- =====================================================================


-- ---------------------------------------------------------------------
-- STEP 1: Create the database
-- ---------------------------------------------------------------------
CREATE DATABASE IF NOT EXISTS olist_ecommerce;
USE olist_ecommerce;

-- Delete old tables first, so we always start clean
DROP TABLE IF EXISTS customers, sellers, products, category_translation,
                     orders, order_items, order_payments, order_reviews,
                     geolocation;


-- ---------------------------------------------------------------------
-- STEP 2: Create the tables
-- ---------------------------------------------------------------------

-- One row per customer ID
CREATE TABLE customers (
  customer_id              CHAR(32) PRIMARY KEY,
  customer_unique_id       CHAR(32),      -- the real person (one person can have many customer_ids)
  customer_zip_code_prefix VARCHAR(5),
  customer_city            VARCHAR(100),
  customer_state           CHAR(2)
);

-- One row per seller
CREATE TABLE sellers (
  seller_id              CHAR(32) PRIMARY KEY,
  seller_zip_code_prefix VARCHAR(5),
  seller_city            VARCHAR(100),
  seller_state           CHAR(2)
);

-- One row per product
-- ("lenght" is spelled wrong in the original CSV, we keep it the same)
CREATE TABLE products (
  product_id                 CHAR(32) PRIMARY KEY,
  product_category_name      VARCHAR(100),
  product_name_lenght        INT,
  product_description_lenght INT,
  product_photos_qty         INT,
  product_weight_g           INT,
  product_length_cm          INT,
  product_height_cm          INT,
  product_width_cm           INT
);

-- Portuguese category name -> English category name
CREATE TABLE category_translation (
  product_category_name         VARCHAR(100) PRIMARY KEY,
  product_category_name_english VARCHAR(100)
);

-- One row per order
CREATE TABLE orders (
  order_id                      CHAR(32) PRIMARY KEY,
  customer_id                   CHAR(32),
  order_status                  VARCHAR(30),
  order_purchase_timestamp      DATETIME,
  order_approved_at             DATETIME,
  order_delivered_carrier_date  DATETIME,
  order_delivered_customer_date DATETIME,
  order_estimated_delivery_date DATETIME
);

-- One row per item inside an order (an order can have many items)
CREATE TABLE order_items (
  order_id            CHAR(32),
  order_item_id       INT,
  product_id          CHAR(32),
  seller_id           CHAR(32),
  shipping_limit_date DATETIME,
  price               DECIMAL(10,2),
  freight_value       DECIMAL(10,2),   -- shipping cost
  PRIMARY KEY (order_id, order_item_id)
);

-- One row per payment (an order can be paid in more than one way)
CREATE TABLE order_payments (
  order_id             CHAR(32),
  payment_sequential   INT,
  payment_type         VARCHAR(30),
  payment_installments INT,
  payment_value        DECIMAL(10,2),
  PRIMARY KEY (order_id, payment_sequential)
);

-- Customer reviews
-- The same review_id can appear for 2 different orders,
-- so the key is review_id + order_id (otherwise 814 reviews get lost).
CREATE TABLE order_reviews (
  review_id               CHAR(32),
  order_id                CHAR(32),
  review_score            INT,
  review_comment_title    TEXT,
  review_comment_message  TEXT,
  review_creation_date    DATETIME,
  review_answer_timestamp DATETIME,
  PRIMARY KEY (review_id, order_id)
);

-- Zip code -> latitude / longitude (zip codes repeat, so no primary key)
-- DECIMAL(13,10) keeps the full detail of the coordinates.
CREATE TABLE geolocation (
  geolocation_zip_code_prefix VARCHAR(5),
  geolocation_lat             DECIMAL(13,10),
  geolocation_lng             DECIMAL(13,10),
  geolocation_city            VARCHAR(100),
  geolocation_state           CHAR(2)
);

-- Indexes make the JOINs in file 3 much faster
CREATE INDEX idx_orders_customer ON orders (customer_id);
CREATE INDEX idx_items_product   ON order_items (product_id);
CREATE INDEX idx_items_seller    ON order_items (seller_id);
CREATE INDEX idx_reviews_order   ON order_reviews (order_id);
CREATE INDEX idx_geo_zip         ON geolocation (geolocation_zip_code_prefix);


-- ---------------------------------------------------------------------
-- STEP 3: Load the CSV files
-- ---------------------------------------------------------------------

-- Allow MySQL to read files from your computer (needs admin rights)
SET GLOBAL local_infile = 1;

-- Customers
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/olist_customers_dataset.csv'
INTO TABLE customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- Sellers
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/olist_sellers_dataset.csv'
INTO TABLE sellers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- Products (empty cells become NULL instead of an error)
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/olist_products_dataset.csv'
INTO TABLE products
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(product_id, @category, @name_len, @desc_len, @photos, @weight, @length, @height, @width)
SET product_category_name      = NULLIF(@category, ''),
    product_name_lenght        = NULLIF(@name_len, ''),
    product_description_lenght = NULLIF(@desc_len, ''),
    product_photos_qty         = NULLIF(@photos, ''),
    product_weight_g           = NULLIF(@weight, ''),
    product_length_cm          = NULLIF(@length, ''),
    product_height_cm          = NULLIF(@height, ''),
    product_width_cm           = NULLIF(@width, '');

-- Category translation (this file uses Windows line endings \r\n)
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/product_category_name_translation.csv'
INTO TABLE category_translation
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES;

-- Orders (empty dates become NULL)
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/olist_orders_dataset.csv'
INTO TABLE orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, customer_id, order_status, @purchase, @approved, @carrier, @delivered, @estimated)
SET order_purchase_timestamp      = NULLIF(@purchase, ''),
    order_approved_at             = NULLIF(@approved, ''),
    order_delivered_carrier_date  = NULLIF(@carrier, ''),
    order_delivered_customer_date = NULLIF(@delivered, ''),
    order_estimated_delivery_date = NULLIF(@estimated, '');

-- Order items
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/olist_order_items_dataset.csv'
INTO TABLE order_items
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- Order payments
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/olist_order_payments_dataset.csv'
INTO TABLE order_payments
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- Order reviews (comments can be empty, this file uses \r\n line endings)
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/olist_order_reviews_dataset.csv'
INTO TABLE order_reviews
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES
(review_id, order_id, review_score, @title, @message, @created, @answered)
SET review_comment_title    = NULLIF(@title, ''),
    review_comment_message  = NULLIF(@message, ''),
    review_creation_date    = NULLIF(@created, ''),
    review_answer_timestamp = NULLIF(@answered, '');

-- Geolocation (big file, takes a little while)
LOAD DATA LOCAL INFILE 'C:/Users/ASUS/OneDrive/Desktop/data analytics/Olist - SQL Project/data/olist_geolocation_dataset.csv'
INTO TABLE geolocation
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES;

-- Now open 02_data_checks.sql and run query 1 to check the row counts.
