/*
E-COMMERCE SALES, CUSTOMER BEHAVIOUR & PROFITABILITY ANALYSIS
MySQL 8.0+ | Source: final_superstore_analysis.csv (9,994 rows; 25 columns)

IMPORTANT:
- This script creates the database/table and provides the import command and analysis.
- Edit the file path in LOAD DATA LOCAL INFILE to the actual CSV location on YOUR PC.
- Run the LOAD DATA statement only after enabling LOCAL INFILE in Workbench/server.
- If Workbench import wizard is easier, import into ecommerce_analysis.superstore_analysis
  and skip the LOAD DATA statement.
- Do not DROP existing databases or tables.
*/

CREATE DATABASE IF NOT EXISTS ecommerce_analysis;
USE ecommerce_analysis;

CREATE TABLE IF NOT EXISTS superstore_analysis (
    `Row ID` INT NOT NULL,
    `Order ID` VARCHAR(20) NOT NULL,
    `Order Date` DATE NOT NULL,
    `Ship Date` DATE NOT NULL,
    `Ship Mode` VARCHAR(20) NOT NULL,
    `Customer ID` VARCHAR(12) NOT NULL,
    `Customer Name` VARCHAR(100) NOT NULL,
    `Segment` VARCHAR(20) NOT NULL,
    `Country` VARCHAR(50) NOT NULL,
    `City` VARCHAR(100) NOT NULL,
    `State` VARCHAR(100) NOT NULL,
    `Postal Code` INT NULL,
    `Region` VARCHAR(20) NOT NULL,
    `Product ID` VARCHAR(20) NOT NULL,
    `Category` VARCHAR(30) NOT NULL,
    `Sub-Category` VARCHAR(30) NOT NULL,
    `Product Name` VARCHAR(255) NOT NULL,
    `Sales` DECIMAL(12,2) NOT NULL,
    `Quantity` INT NOT NULL,
    `Discount` DECIMAL(6,4) NOT NULL,
    `Profit` DECIMAL(14,4) NOT NULL,
    `Shipping Days` INT NOT NULL,
    `Profit Margin` DECIMAL(12,4) NOT NULL,
    `Year` SMALLINT NOT NULL,
    `Month` TINYINT NOT NULL,
    PRIMARY KEY (`Row ID`),
    INDEX idx_order_date (`Order Date`),
    INDEX idx_customer_id (`Customer ID`),
    INDEX idx_category_subcategory (`Category`, `Sub-Category`),
    INDEX idx_region (`Region`)
);

-- OPTIONAL CSV LOAD: replace the path with the full path to your local CSV file.
-- Example: 'C:/Users/YourName/Downloads/final_superstore_analysis.csv'
-- If the import wizard is used instead, do NOT run this block.
-- SET GLOBAL local_infile = 1; -- requires appropriate privileges; may need server restart/settings
-- LOAD DATA LOCAL INFILE 'C:/REPLACE/WITH/YOUR/PATH/final_superstore_analysis.csv'
-- INTO TABLE superstore_analysis
-- CHARACTER SET utf8mb4
-- FIELDS TERMINATED BY ',' ENCLOSED BY '"'
-- LINES TERMINATED BY '\\n'
-- IGNORE 1 LINES
-- (`Row ID`, `Order ID`, @order_date, @ship_date, `Ship Mode`, `Customer ID`,
--  `Customer Name`, `Segment`, `Country`, `City`, `State`, `Postal Code`, `Region`,
--  `Product ID`, `Category`, `Sub-Category`, `Product Name`, `Sales`, `Quantity`,
--  `Discount`, `Profit`, `Shipping Days`, `Profit Margin`, `Year`, `Month`)
-- SET `Order Date` = STR_TO_DATE(@order_date, '%Y-%m-%d'),
--     `Ship Date` = STR_TO_DATE(@ship_date, '%Y-%m-%d');

-- 0. DATA LOAD VALIDATION: expected row count = 9994.
SELECT COUNT(*) AS total_rows FROM superstore_analysis;
SELECT COUNT(DISTINCT `Row ID`) AS unique_row_ids FROM superstore_analysis;

-- 1. OVERALL BUSINESS KPIs.
SELECT
  ROUND(SUM(`Sales`), 2) AS total_sales,
  ROUND(SUM(`Profit`), 2) AS total_profit,
  SUM(`Quantity`) AS units_sold,
  COUNT(DISTINCT `Order ID`) AS unique_orders,
  COUNT(DISTINCT `Customer ID`) AS unique_customers,
  ROUND(100 * SUM(`Profit`) / NULLIF(SUM(`Sales`), 0), 2) AS overall_profit_margin_pct,
  ROUND(AVG(`Shipping Days`), 2) AS avg_shipping_days
FROM superstore_analysis;

-- 2. YEARLY SALES AND PROFIT TREND.
SELECT `Year`, ROUND(SUM(`Sales`),2) AS sales, ROUND(SUM(`Profit`),2) AS profit,
       ROUND(100*SUM(`Profit`)/NULLIF(SUM(`Sales`),0),2) AS margin_pct
FROM superstore_analysis GROUP BY `Year` ORDER BY `Year`;

-- 3. MONTHLY TREND.
SELECT `Year`, `Month`, ROUND(SUM(`Sales`),2) AS sales, ROUND(SUM(`Profit`),2) AS profit
FROM superstore_analysis GROUP BY `Year`,`Month` ORDER BY `Year`,`Month`;

-- 4. CUSTOMER SEGMENT PERFORMANCE.
SELECT `Segment`, COUNT(DISTINCT `Customer ID`) AS customers,
       COUNT(DISTINCT `Order ID`) AS orders, ROUND(SUM(`Sales`),2) AS sales,
       ROUND(SUM(`Profit`),2) AS profit,
       ROUND(100*SUM(`Profit`)/NULLIF(SUM(`Sales`),0),2) AS margin_pct
FROM superstore_analysis GROUP BY `Segment` ORDER BY sales DESC;

-- 5. CATEGORY PROFITABILITY.
SELECT `Category`, ROUND(SUM(`Sales`),2) AS sales, ROUND(SUM(`Profit`),2) AS profit,
       SUM(`Quantity`) AS units,
       ROUND(100*SUM(`Profit`)/NULLIF(SUM(`Sales`),0),2) AS margin_pct
FROM superstore_analysis GROUP BY `Category` ORDER BY profit DESC;

-- 6. SUB-CATEGORY PROFITABILITY (lowest profit first).
SELECT `Category`,`Sub-Category`, ROUND(SUM(`Sales`),2) AS sales,
       ROUND(SUM(`Profit`),2) AS profit,
       ROUND(100*SUM(`Profit`)/NULLIF(SUM(`Sales`),0),2) AS margin_pct
FROM superstore_analysis GROUP BY `Category`,`Sub-Category` ORDER BY profit ASC;

-- 7. REGIONAL PERFORMANCE.
SELECT `Region`, ROUND(SUM(`Sales`),2) AS sales, ROUND(SUM(`Profit`),2) AS profit,
       ROUND(100*SUM(`Profit`)/NULLIF(SUM(`Sales`),0),2) AS margin_pct
FROM superstore_analysis GROUP BY `Region` ORDER BY profit DESC;

-- 8. TOP 10 CUSTOMERS BY SALES.
SELECT `Customer ID`,`Customer Name`, COUNT(DISTINCT `Order ID`) AS orders,
       ROUND(SUM(`Sales`),2) AS sales, ROUND(SUM(`Profit`),2) AS profit
FROM superstore_analysis GROUP BY `Customer ID`,`Customer Name`
ORDER BY sales DESC LIMIT 10;

-- 9. REPEAT CUSTOMER RATE (more than one distinct order).
WITH customer_order_counts AS (
  SELECT `Customer ID`, COUNT(DISTINCT `Order ID`) AS order_count
  FROM superstore_analysis GROUP BY `Customer ID`
)
SELECT COUNT(*) AS customers,
       SUM(order_count > 1) AS repeat_customers,
       SUM(order_count = 1) AS one_order_customers,
       ROUND(100*SUM(order_count > 1)/COUNT(*),2) AS repeat_customer_pct
FROM customer_order_counts;

-- 10. DISCOUNT BAND ANALYSIS. Association only; this does not prove causation.
SELECT CASE WHEN `Discount` = 0 THEN '0%'
            WHEN `Discount` <= 0.20 THEN '1%-20%'
            WHEN `Discount` <= 0.40 THEN '21%-40%'
            ELSE 'Above 40%' END AS discount_band,
       COUNT(*) AS order_lines, ROUND(AVG(`Profit`),2) AS avg_profit_per_line,
       ROUND(SUM(`Sales`),2) AS sales, ROUND(SUM(`Profit`),2) AS profit
FROM superstore_analysis GROUP BY discount_band
ORDER BY MIN(`Discount`);

-- 11. SHIPPING MODE PERFORMANCE.
SELECT `Ship Mode`, COUNT(DISTINCT `Order ID`) AS orders,
       ROUND(AVG(`Shipping Days`),2) AS avg_shipping_days,
       ROUND(SUM(`Sales`),2) AS sales, ROUND(SUM(`Profit`),2) AS profit
FROM superstore_analysis GROUP BY `Ship Mode` ORDER BY avg_shipping_days;

-- 12. TOP 20 LOSS-MAKING PRODUCTS.
SELECT `Product ID`,`Product Name`, ROUND(SUM(`Sales`),2) AS sales,
       ROUND(SUM(`Profit`),2) AS profit
FROM superstore_analysis GROUP BY `Product ID`,`Product Name`
HAVING SUM(`Profit`) < 0 ORDER BY profit ASC LIMIT 20;

-- 13. STATE-LEVEL PERFORMANCE.
SELECT `State`, ROUND(SUM(`Sales`),2) AS sales, ROUND(SUM(`Profit`),2) AS profit
FROM superstore_analysis GROUP BY `State` ORDER BY profit DESC;

-- 14. CUSTOMER LIFETIME VALUE PROXY: total historical sales/profit per customer.
SELECT `Customer ID`,`Customer Name`, COUNT(DISTINCT `Order ID`) AS orders,
       ROUND(SUM(`Sales`),2) AS lifetime_sales,
       ROUND(SUM(`Profit`),2) AS lifetime_profit
FROM superstore_analysis GROUP BY `Customer ID`,`Customer Name`
ORDER BY lifetime_sales DESC LIMIT 20;

-- 15. ORDER VALUE: aggregate line items to order level, then summarize.
WITH order_totals AS (
  SELECT `Order ID`, SUM(`Sales`) AS order_sales, SUM(`Profit`) AS order_profit
  FROM superstore_analysis GROUP BY `Order ID`
)
SELECT COUNT(*) AS orders, ROUND(AVG(order_sales),2) AS avg_order_value,
       ROUND(MIN(order_sales),2) AS min_order_value,
       ROUND(MAX(order_sales),2) AS max_order_value
FROM order_totals;

-- 16. PROFITABILITY CHECK BY DISCOUNT RATE.
SELECT `Discount`, COUNT(*) AS lines, ROUND(AVG(`Profit`),2) AS avg_profit,
       ROUND(SUM(`Profit`),2) AS total_profit
FROM superstore_analysis GROUP BY `Discount` ORDER BY `Discount`;

-- 17. DUPLICATE ROW-ID CHECK (expected = 0).
SELECT COUNT(*) - COUNT(DISTINCT `Row ID`) AS duplicate_row_ids
FROM superstore_analysis;

-- 18. DATA QUALITY CHECKS.
SELECT
  SUM(`Sales` < 0) AS negative_sales_rows,
  SUM(`Quantity` <= 0) AS nonpositive_quantity_rows,
  SUM(`Shipping Days` < 0) AS negative_shipping_days_rows,
  SUM(`Month` NOT BETWEEN 1 AND 12) AS invalid_month_rows,
  SUM(`Profit Margin` IS NULL) AS missing_margin_rows
FROM superstore_analysis;
