SET NOCOUNT ON;
GO

DROP VIEW  IF EXISTS vw_Sales;
DROP TABLE IF EXISTS OrderDetails;
DROP TABLE IF EXISTS Orders;
DROP TABLE IF EXISTS Product;
DROP TABLE IF EXISTS ProductSubCategory;
DROP TABLE IF EXISTS ProductCategory;
DROP TABLE IF EXISTS Customer;
DROP TABLE IF EXISTS SalesPerson;
DROP TABLE IF EXISTS Territory;
DROP TABLE IF EXISTS [Status];
DROP TABLE IF EXISTS Sales_Staging;
GO

CREATE TABLE Sales_Staging (
    OrderDetailID      INT,
    OrderID            INT,
    OrderDate          DATE,
    DueDate            DATE,
    ShipDate           DATE,
    StatusID           INT,
    [Status]           VARCHAR(30),
    CustomerID         INT,
    SalesPersonID      INT,
    TerritoryID        INT,
    Territory          VARCHAR(50),
    TerritoryGroup     VARCHAR(50),
    ShipMethodID       INT,
    ShipMethod         VARCHAR(50),
    ProductID          INT,
    Product            VARCHAR(100),
    ProductSubCategory VARCHAR(50),
    ProductCategory    VARCHAR(50),
    OrderQty           INT,
    UnitPrice          DECIMAL(12,4),
    TaxAmt             DECIMAL(12,6),
    Freight            DECIMAL(12,6)
);
GO

BULK INSERT Sales_Staging
FROM 'C:\Data\Sales_raw.csv'
WITH (
    FORMAT          = 'CSV',
    FIRSTROW        = 2,
    FIELDTERMINATOR = ',',
    ROWTERMINATOR   = '0x0a',
    CODEPAGE        = '65001',
    TABLOCK
);
GO

SELECT COUNT(*) AS RowsLoadedFromFile FROM Sales_Staging;
GO

CREATE TABLE [Status] (
    StatusID    INT PRIMARY KEY,
    StatusName  VARCHAR(30) NOT NULL
);

CREATE TABLE Territory (
    TerritoryID    INT PRIMARY KEY,
    TerritoryName  VARCHAR(50) NOT NULL,
    TerritoryGroup VARCHAR(50) NOT NULL
);

CREATE TABLE SalesPerson (SalesPersonID INT PRIMARY KEY);
CREATE TABLE Customer    (CustomerID    INT PRIMARY KEY);

CREATE TABLE ProductCategory (
    CategoryID   INT PRIMARY KEY,
    CategoryName VARCHAR(50) NOT NULL
);

CREATE TABLE ProductSubCategory (
    SubCategoryID   INT PRIMARY KEY,
    SubCategoryName VARCHAR(50) NOT NULL,
    CategoryID      INT NOT NULL REFERENCES ProductCategory(CategoryID)
);

CREATE TABLE Product (
    ProductID     INT PRIMARY KEY,
    ProductName   VARCHAR(100) NOT NULL,
    SubCategoryID INT NOT NULL REFERENCES ProductSubCategory(SubCategoryID)
);

CREATE TABLE Orders (
    OrderID       INT PRIMARY KEY,
    OrderDate     DATE NOT NULL,
    DueDate       DATE NOT NULL,
    ShipDate      DATE NOT NULL,
    StatusID      INT NOT NULL REFERENCES [Status](StatusID),
    CustomerID    INT NOT NULL REFERENCES Customer(CustomerID),
    SalesPersonID INT NOT NULL REFERENCES SalesPerson(SalesPersonID),
    TerritoryID   INT NOT NULL REFERENCES Territory(TerritoryID)
);

CREATE TABLE OrderDetails (
    OrderDetailID INT PRIMARY KEY,
    OrderID       INT NOT NULL REFERENCES Orders(OrderID),
    ProductID     INT NOT NULL REFERENCES Product(ProductID),
    OrderQty      INT NOT NULL,
    UnitPrice     DECIMAL(12,4) NOT NULL,
    TaxAmt        DECIMAL(12,6) NOT NULL,
    Freight       DECIMAL(12,6) NOT NULL
);

CREATE INDEX idx_orders_date     ON Orders(OrderDate);
CREATE INDEX idx_orders_customer ON Orders(CustomerID);
CREATE INDEX idx_od_order        ON OrderDetails(OrderID);
CREATE INDEX idx_od_product      ON OrderDetails(ProductID);
GO

INSERT INTO [Status] (StatusID, StatusName)
SELECT DISTINCT StatusID, [Status] FROM Sales_Staging;

INSERT INTO Territory (TerritoryID, TerritoryName, TerritoryGroup)
SELECT DISTINCT TerritoryID, Territory, TerritoryGroup FROM Sales_Staging;

INSERT INTO SalesPerson (SalesPersonID)
SELECT DISTINCT SalesPersonID FROM Sales_Staging;

INSERT INTO Customer (CustomerID)
SELECT DISTINCT CustomerID FROM Sales_Staging;

INSERT INTO ProductCategory (CategoryID, CategoryName)
SELECT ROW_NUMBER() OVER (ORDER BY ProductCategory), ProductCategory
FROM (SELECT DISTINCT ProductCategory FROM Sales_Staging) x;

INSERT INTO ProductSubCategory (SubCategoryID, SubCategoryName, CategoryID)
SELECT ROW_NUMBER() OVER (ORDER BY x.ProductSubCategory), x.ProductSubCategory, c.CategoryID
FROM (SELECT DISTINCT ProductSubCategory, ProductCategory FROM Sales_Staging) x
JOIN ProductCategory c ON c.CategoryName = x.ProductCategory;

INSERT INTO Product (ProductID, ProductName, SubCategoryID)
SELECT DISTINCT s.ProductID, s.Product, sc.SubCategoryID
FROM Sales_Staging s
JOIN ProductSubCategory sc ON sc.SubCategoryName = s.ProductSubCategory;

INSERT INTO Orders (OrderID, OrderDate, DueDate, ShipDate, StatusID, CustomerID, SalesPersonID, TerritoryID)
SELECT DISTINCT OrderID, OrderDate, DueDate, ShipDate, StatusID, CustomerID, SalesPersonID, TerritoryID
FROM Sales_Staging;

INSERT INTO OrderDetails (OrderDetailID, OrderID, ProductID, OrderQty, UnitPrice, TaxAmt, Freight)
SELECT OrderDetailID, OrderID, ProductID, OrderQty, UnitPrice, TaxAmt, Freight
FROM Sales_Staging;
GO

DROP TABLE IF EXISTS Sales_Staging;
GO

CREATE VIEW vw_Sales AS
SELECT  od.OrderDetailID,
        o.OrderID,
        o.OrderDate,
        o.DueDate,
        o.ShipDate,
        YEAR(o.OrderDate)                        AS OrderYear,
        MONTH(o.OrderDate)                       AS OrderMonth,
        FORMAT(o.OrderDate, 'yyyy-MM')           AS YearMonth,
        s.StatusName,
        o.CustomerID,
        o.SalesPersonID,
        t.TerritoryName,
        t.TerritoryGroup,
        p.ProductID,
        p.ProductName,
        sc.SubCategoryName,
        c.CategoryName,
        od.OrderQty,
        od.UnitPrice,
        od.OrderQty * od.UnitPrice               AS LineTotal,
        od.TaxAmt,
        od.Freight,
        CASE WHEN s.StatusName IN ('Cancelled','Rejected') THEN 0 ELSE 1 END AS IsValid
FROM OrderDetails od
JOIN Orders             o  ON o.OrderID        = od.OrderID
JOIN [Status]           s  ON s.StatusID       = o.StatusID
JOIN Territory          t  ON t.TerritoryID    = o.TerritoryID
JOIN Product            p  ON p.ProductID      = od.ProductID
JOIN ProductSubCategory sc ON sc.SubCategoryID = p.SubCategoryID
JOIN ProductCategory    c  ON c.CategoryID     = sc.CategoryID;
GO

-- Q1. Row counts per table (sanity check)
SELECT 'Orders' AS TableName, COUNT(*) AS NumRows FROM Orders
UNION ALL SELECT 'OrderDetails', COUNT(*) FROM OrderDetails
UNION ALL SELECT 'Product',      COUNT(*) FROM Product
UNION ALL SELECT 'Customer',     COUNT(*) FROM Customer
UNION ALL SELECT 'SalesPerson',  COUNT(*) FROM SalesPerson
UNION ALL SELECT 'Territory',    COUNT(*) FROM Territory;

-- Q2. Overall KPIs
SELECT  ROUND(SUM(LineTotal), 2)                         AS TotalRevenue,
        ROUND(SUM(TaxAmt), 2)                            AS TotalTax,
        ROUND(SUM(Freight), 2)                           AS TotalFreight,
        COUNT(DISTINCT OrderID)                          AS TotalOrders,
        COUNT(DISTINCT CustomerID)                       AS TotalCustomers,
        SUM(OrderQty)                                    AS UnitsSold,
        ROUND(SUM(LineTotal) * 1.0 / COUNT(DISTINCT OrderID), 2) AS AvgOrderValue
FROM vw_Sales
WHERE IsValid = 1;

-- Q3. Orders by status (count, revenue, share)
SELECT  StatusName,
        COUNT(*)                                   AS OrderLines,
        ROUND(SUM(LineTotal), 2)                   AS Revenue,
        ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2) AS LinesPct
FROM vw_Sales
GROUP BY StatusName
ORDER BY Revenue DESC;

-- Q4. Revenue by year (+ months covered, because 2011 and 2014 are partial)
SELECT  OrderYear,
        COUNT(DISTINCT YearMonth)                  AS MonthsCovered,
        ROUND(SUM(LineTotal), 2)                   AS Revenue,
        ROUND(SUM(LineTotal) / COUNT(DISTINCT YearMonth), 2) AS RevenuePerMonth
FROM vw_Sales
WHERE IsValid = 1
GROUP BY OrderYear
ORDER BY OrderYear;

-- Q5. Monthly revenue with month-over-month growth %
WITH monthly AS (
    SELECT YearMonth, SUM(LineTotal) AS Revenue
    FROM vw_Sales
    WHERE IsValid = 1
    GROUP BY YearMonth
)
SELECT  YearMonth,
        ROUND(Revenue, 2)                                         AS Revenue,
        ROUND(LAG(Revenue) OVER (ORDER BY YearMonth), 2)          AS PrevMonth,
        ROUND(100.0 * (Revenue - LAG(Revenue) OVER (ORDER BY YearMonth))
              / LAG(Revenue) OVER (ORDER BY YearMonth), 2)        AS MoM_GrowthPct
FROM monthly
ORDER BY YearMonth;

-- Q6. Running (cumulative) revenue by month
WITH monthly AS (
    SELECT YearMonth, SUM(LineTotal) AS Revenue
    FROM vw_Sales WHERE IsValid = 1
    GROUP BY YearMonth
)
SELECT  YearMonth,
        ROUND(Revenue, 2) AS Revenue,
        ROUND(SUM(Revenue) OVER (ORDER BY YearMonth), 2) AS CumulativeRevenue
FROM monthly
ORDER BY YearMonth;

-- Q7. Revenue by category with share %
SELECT  CategoryName,
        SUM(OrderQty)                                   AS Units,
        ROUND(SUM(LineTotal), 2)                        AS Revenue,
        ROUND(100.0 * SUM(LineTotal) / SUM(SUM(LineTotal)) OVER (), 2) AS RevenuePct
FROM vw_Sales
WHERE IsValid = 1
GROUP BY CategoryName
ORDER BY Revenue DESC;

-- Q8. Top 10 sub-categories by revenue
SELECT TOP 10 CategoryName, SubCategoryName,
        ROUND(SUM(LineTotal), 2) AS Revenue,
        SUM(OrderQty)            AS Units
FROM vw_Sales
WHERE IsValid = 1
GROUP BY CategoryName, SubCategoryName
ORDER BY Revenue DESC;

-- Q9. Top 10 products by revenue
SELECT TOP 10 ProductName,
        CategoryName,
        SUM(OrderQty)            AS Units,
        ROUND(SUM(LineTotal), 2) AS Revenue
FROM vw_Sales
WHERE IsValid = 1
GROUP BY ProductID, ProductName, CategoryName
ORDER BY Revenue DESC;

-- Q10. Top 3 products inside each category (window function RANK)
SELECT CategoryName, ProductName, Revenue, RankInCategory
FROM (
    SELECT  CategoryName, ProductName,
            ROUND(SUM(LineTotal), 2) AS Revenue,
            RANK() OVER (PARTITION BY CategoryName ORDER BY SUM(LineTotal) DESC) AS RankInCategory
    FROM vw_Sales
    WHERE IsValid = 1
    GROUP BY CategoryName, ProductName
) ranked
WHERE RankInCategory <= 3
ORDER BY CategoryName, RankInCategory;

-- Q11. Pareto: how much revenue comes from the top products (cumulative %)
WITH prod AS (
    SELECT ProductName, SUM(LineTotal) AS Revenue
    FROM vw_Sales WHERE IsValid = 1
    GROUP BY ProductName
)
SELECT TOP 20 ProductName,
        ROUND(Revenue, 2) AS Revenue,
        ROUND(100.0 * SUM(Revenue) OVER (ORDER BY Revenue DESC) / SUM(Revenue) OVER (), 2) AS CumulativePct
FROM prod
ORDER BY Revenue DESC;

-- Q12. Revenue by territory
SELECT  TerritoryGroup, TerritoryName,
        COUNT(DISTINCT OrderID)    AS Orders,
        COUNT(DISTINCT CustomerID) AS Customers,
        ROUND(SUM(LineTotal), 2)   AS Revenue,
        ROUND(SUM(LineTotal) / COUNT(DISTINCT OrderID), 2) AS AvgOrderValue,
        ROUND(100.0 * SUM(LineTotal) / SUM(SUM(LineTotal)) OVER (), 2) AS RevenuePct
FROM vw_Sales
WHERE IsValid = 1
GROUP BY TerritoryGroup, TerritoryName
ORDER BY Revenue DESC;

-- Q13. Revenue: territory x category (pivot with CASE)
SELECT  TerritoryName,
        ROUND(SUM(CASE WHEN CategoryName = 'Bikes'       THEN LineTotal ELSE 0 END), 0) AS Bikes,
        ROUND(SUM(CASE WHEN CategoryName = 'Components'  THEN LineTotal ELSE 0 END), 0) AS Components,
        ROUND(SUM(CASE WHEN CategoryName = 'Clothing'    THEN LineTotal ELSE 0 END), 0) AS Clothing,
        ROUND(SUM(CASE WHEN CategoryName = 'Accessories' THEN LineTotal ELSE 0 END), 0) AS Accessories
FROM vw_Sales
WHERE IsValid = 1
GROUP BY TerritoryName
ORDER BY Bikes DESC;

-- Q14. Sales person performance + rank
SELECT  SalesPersonID,
        COUNT(DISTINCT OrderID)    AS Orders,
        COUNT(DISTINCT CustomerID) AS Customers,
        ROUND(SUM(LineTotal), 2)   AS Revenue,
        RANK() OVER (ORDER BY SUM(LineTotal) DESC) AS RevenueRank
FROM vw_Sales
WHERE IsValid = 1
GROUP BY SalesPersonID
ORDER BY RevenueRank;

-- Q15. Top 10 customers
SELECT TOP 10 CustomerID,
        COUNT(DISTINCT OrderID)  AS Orders,
        ROUND(SUM(LineTotal), 2) AS Revenue,
        MIN(OrderDate)           AS FirstOrder,
        MAX(OrderDate)           AS LastOrder
FROM vw_Sales
WHERE IsValid = 1
GROUP BY CustomerID
ORDER BY Revenue DESC;

-- Q16. Customer segmentation by revenue quartile (NTILE)
WITH cust AS (
    SELECT CustomerID, SUM(LineTotal) AS Revenue
    FROM vw_Sales WHERE IsValid = 1
    GROUP BY CustomerID
),
seg AS (
    SELECT CustomerID, Revenue, NTILE(4) OVER (ORDER BY Revenue DESC) AS Quartile
    FROM cust
)
SELECT  Quartile,
        COUNT(*)                 AS Customers,
        ROUND(SUM(Revenue), 2)   AS Revenue,
        ROUND(AVG(Revenue), 2)   AS AvgRevenue
FROM seg
GROUP BY Quartile
ORDER BY Quartile;

-- Q17. Orders per customer distribution
WITH c AS (
    SELECT CustomerID, COUNT(DISTINCT OrderID) AS Orders
    FROM vw_Sales WHERE IsValid = 1
    GROUP BY CustomerID
)
SELECT Orders AS OrdersPerCustomer, COUNT(*) AS Customers
FROM c
GROUP BY Orders
ORDER BY Orders;

-- Q18. Customers who bought in every year (loyal customers)
SELECT TOP 20 CustomerID, COUNT(DISTINCT OrderYear) AS YearsActive, ROUND(SUM(LineTotal), 2) AS Revenue
FROM vw_Sales
WHERE IsValid = 1
GROUP BY CustomerID
HAVING COUNT(DISTINCT OrderYear) = (SELECT COUNT(DISTINCT OrderYear) FROM vw_Sales WHERE IsValid = 1)
ORDER BY Revenue DESC;

-- Q19. Category revenue year-over-year growth
WITH y AS (
    SELECT CategoryName, OrderYear, SUM(LineTotal) AS Revenue, COUNT(DISTINCT YearMonth) AS Months
    FROM vw_Sales WHERE IsValid = 1
    GROUP BY CategoryName, OrderYear
)
SELECT  CategoryName, OrderYear,
        ROUND(Revenue / Months, 2) AS RevenuePerMonth,
        ROUND(100.0 * (Revenue/Months - LAG(Revenue/Months) OVER (PARTITION BY CategoryName ORDER BY OrderYear))
              / LAG(Revenue/Months) OVER (PARTITION BY CategoryName ORDER BY OrderYear), 2) AS YoY_GrowthPct
FROM y
ORDER BY CategoryName, OrderYear;

-- Q20. Orders larger than the average order value
WITH o AS (
    SELECT OrderID, SUM(LineTotal) AS OrderValue
    FROM vw_Sales WHERE IsValid = 1
    GROUP BY OrderID
)
SELECT TOP 15 OrderID, ROUND(OrderValue, 2) AS OrderValue
FROM o
WHERE OrderValue > (SELECT AVG(OrderValue) FROM o)
ORDER BY OrderValue DESC;

-- Q21. Shipping performance: days between order and ship date by territory
SELECT  t.TerritoryName,
        ROUND(AVG(CAST(DATEDIFF(day, o.OrderDate, o.ShipDate) AS DECIMAL(10,2))), 2) AS AvgDaysToShip,
        MAX(DATEDIFF(day, o.OrderDate, o.ShipDate))                AS MaxDaysToShip
FROM Orders o
JOIN Territory t ON t.TerritoryID = o.TerritoryID
GROUP BY t.TerritoryName
ORDER BY AvgDaysToShip DESC;

-- Q22. Products that were NEVER sold (LEFT JOIN anti-join)
SELECT p.ProductID, p.ProductName
FROM Product p
LEFT JOIN OrderDetails od ON od.ProductID = p.ProductID
WHERE od.OrderDetailID IS NULL;

-- Q23. Average tax and freight rate by category
SELECT  CategoryName,
        ROUND(100.0 * SUM(TaxAmt)  / SUM(LineTotal), 2) AS TaxRatePct,
        ROUND(100.0 * SUM(Freight) / SUM(LineTotal), 2) AS FreightRatePct
FROM vw_Sales
WHERE IsValid = 1
GROUP BY CategoryName;
