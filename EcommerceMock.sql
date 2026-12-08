-- E-commerce practice | SQL Server / SSMS
-- Run one numbered block at a time: highlight it, then press F5.
-- Do not run the whole file against an existing setup.
-- Skip CREATE and INSERT blocks for anything you already created or inserted.
-- Numeric IDs in INSERTs and SELECTs are examples. Use the actual IDs from OUTPUT.

-- SECTION 1: CREATE DATABASE AND TABLES

-- 1.1 Create the database (skip if it already exists)
CREATE DATABASE EcommerceMockDb;
GO

-- Before continuing, select EcommerceMockDb in the SSMS database dropdown.

-- 1.2 Create Customer
CREATE TABLE dbo.Customer (
    CustomerId INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(100) NOT NULL,
    Email NVARCHAR(255) NOT NULL UNIQUE
);
GO

-- 1.3 Create Product
CREATE TABLE dbo.Product (
    ProductId INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(100) NOT NULL,
    CurrentPrice DECIMAL(12,2) NOT NULL CHECK (CurrentPrice >= 0)
);
GO

-- 1.4 Create Orders
CREATE TABLE dbo.Orders (
    OrderId INT IDENTITY(1,1) PRIMARY KEY,
    CustomerId INT NOT NULL,
    OrderDate DATETIME2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT FK_Orders_Customer
        FOREIGN KEY (CustomerId) REFERENCES dbo.Customer(CustomerId)
);
GO

-- 1.5 Create OrderItems
CREATE TABLE dbo.OrderItems (
    OrderId INT NOT NULL,
    ProductId INT NOT NULL,
    Quantity INT NOT NULL CHECK (Quantity > 0),
    UnitPrice DECIMAL(12,2) NOT NULL CHECK (UnitPrice >= 0),
    CONSTRAINT PK_OrderItems PRIMARY KEY (OrderId, ProductId),
    CONSTRAINT FK_OrderItems_Orders
        FOREIGN KEY (OrderId) REFERENCES dbo.Orders(OrderId),
    CONSTRAINT FK_OrderItems_Product
        FOREIGN KEY (ProductId) REFERENCES dbo.Product(ProductId)
);
GO

-- SECTION 2: INSERT SAMPLE DATA

-- 2.1 Insert Ravi and note the CustomerId
INSERT dbo.Customer (Name, Email)
OUTPUT inserted.CustomerId
VALUES (N'Ravi', N'ravi@example.com');
GO

-- 2.2 Insert Keyboard and note the ProductId
INSERT dbo.Product (Name, CurrentPrice)
OUTPUT inserted.ProductId
VALUES (N'Keyboard', 25.00);
GO

-- 2.3 Insert Mouse and note the ProductId
INSERT dbo.Product (Name, CurrentPrice)
OUTPUT inserted.ProductId
VALUES (N'Mouse', 12.00);
GO

-- 2.4 Insert Ravi's order: replace 1 with Ravi's CustomerId; note the OrderId
INSERT dbo.Orders (CustomerId)
OUTPUT inserted.OrderId
VALUES (1);
GO

-- 2.5 Add keyboards: replace the first 1 with your OrderId and the final 1 with the Keyboard ProductId
INSERT dbo.OrderItems (OrderId, ProductId, Quantity, UnitPrice)
SELECT 1, ProductId, 2, CurrentPrice
FROM dbo.Product
WHERE ProductId = 1;
GO

-- 2.6 Add mouse: replace the first 1 with your OrderId and the final 2 with the Mouse ProductId
INSERT dbo.OrderItems (OrderId, ProductId, Quantity, UnitPrice)
SELECT 1, ProductId, 1, CurrentPrice
FROM dbo.Product
WHERE ProductId = 2;
GO

-- SECTION 3: RUN THREE SELECT QUERIES

-- 3.1 Show Ravi's orders: replace 1 with Ravi's CustomerId
SELECT c.Name AS Customer, o.OrderId, o.OrderDate
FROM dbo.Orders AS o
JOIN dbo.Customer AS c ON c.CustomerId = o.CustomerId
WHERE o.CustomerId = 1;
GO

-- 3.2 Show the order items: replace 1 with your OrderId
SELECT p.Name AS Product, oi.Quantity, oi.UnitPrice,
       oi.Quantity * oi.UnitPrice AS LineTotal
FROM dbo.OrderItems AS oi
JOIN dbo.Product AS p ON p.ProductId = oi.ProductId
WHERE oi.OrderId = 1;
GO

-- 3.3 Show the order total: replace 1 with your OrderId
SELECT SUM(Quantity * UnitPrice) AS OrderTotal
FROM dbo.OrderItems
WHERE OrderId = 1;
GO

-- Expected: Ravi has one order; Keyboard 2 x 25.00, Mouse 1 x 12.00.
-- Order total: 62.00.
