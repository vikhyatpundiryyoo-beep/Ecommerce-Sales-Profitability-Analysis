
USE ecommerce_analysis;

-- 1. Sales and Profit by Category
SELECT
    Category,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit,
    ROUND(SUM(Profit) / SUM(Sales) * 100, 2) AS Profit_Margin_Percent
FROM superstore_analysis
GROUP BY Category
ORDER BY Total_Sales DESC;

-- 2. Sales and Profit by Region
SELECT
    Region,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit,
    ROUND(SUM(Profit) / SUM(Sales) * 100, 2) AS Profit_Margin_Percent
FROM superstore_analysis
GROUP BY Region
ORDER BY Total_Profit DESC;

-- 3. Top 10 Most Profitable Products
SELECT
    `Product Name`,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit
FROM superstore_analysis
GROUP BY `Product Name`
ORDER BY Total_Profit DESC
LIMIT 10;

-- 4. Top 10 Loss-Making Products
SELECT
    `Product Name`,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit
FROM superstore_analysis
GROUP BY `Product Name`
HAVING SUM(Profit) < 0
ORDER BY Total_Profit ASC
LIMIT 10;

-- 5. Top 10 Customers by Sales
SELECT
    `Customer Name`,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit
FROM superstore_analysis
GROUP BY `Customer Name`
ORDER BY Total_Sales DESC
LIMIT 10;

-- 6. Monthly Sales and Profit
SELECT
    `Year`,
    `Month`,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit
FROM superstore_analysis
GROUP BY `Year`, `Month`
ORDER BY `Year`, `Month`;

-- 7. Discount vs Profit
SELECT
    Discount,
    COUNT(*) AS Number_of_Orders,
    ROUND(AVG(Sales), 2) AS Average_Sales,
    ROUND(AVG(Profit), 2) AS Average_Profit
FROM superstore_analysis
GROUP BY Discount
ORDER BY Discount;

-- 8. Sales and Profit by Segment
SELECT
    Segment,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit
FROM superstore_analysis
GROUP BY Segment
ORDER BY Total_Sales DESC;

-- 9. Shipping Mode Performance
SELECT
    `Ship Mode`,
    COUNT(*) AS Number_of_Orders,
    ROUND(AVG(`Shipping Days`), 2) AS Average_Shipping_Days,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit
FROM superstore_analysis
GROUP BY `Ship Mode`
ORDER BY Total_Sales DESC;

-- 10. Overall Business Performance
SELECT
    COUNT(*) AS Total_Records,
    COUNT(DISTINCT `Order ID`) AS Unique_Orders,
    COUNT(DISTINCT `Customer ID`) AS Unique_Customers,
    ROUND(SUM(Sales), 2) AS Total_Sales,
    ROUND(SUM(Profit), 2) AS Total_Profit,
    ROUND(SUM(Profit) / SUM(Sales) * 100, 2) AS Overall_Profit_Margin
FROM superstore_analysis;
