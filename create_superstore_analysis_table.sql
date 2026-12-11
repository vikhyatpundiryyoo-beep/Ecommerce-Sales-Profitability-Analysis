CREATE DATABASE IF NOT EXISTS ecommerce_analysis;
USE ecommerce_analysis;

CREATE TABLE IF NOT EXISTS superstore_analysis (
    `Row ID` INT NOT NULL PRIMARY KEY,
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
    `Month` TINYINT NOT NULL
);
