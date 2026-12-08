-- Purchase Order practice | SQL Server / SSMS
-- Like EcommerceMock.sql: highlight one numbered block and press F5.
-- Skip any CREATE or INSERT you have already done.
-- IDs in sample INSERTs are examples. Use the actual IDs printed by OUTPUT.
-- No stored procedures, triggers, or variables shared between blocks.

-- SECTION 1: CREATE DATABASE AND TABLES
-- 1.0 Create the database if needed
IF DB_ID(N'PurchaseOrderMockDb') IS NULL
    CREATE DATABASE PurchaseOrderMockDb;
GO

-- Before continuing, select PurchaseOrderMockDb in the SSMS database dropdown.

-- 1.1 Create Supplier
CREATE TABLE dbo.Supplier (
    SupplierId int IDENTITY PRIMARY KEY,
    Name nvarchar(100) NOT NULL
);
GO

-- 1.2 Create Warehouse
CREATE TABLE dbo.Warehouse (
    WarehouseId int IDENTITY PRIMARY KEY,
    Name nvarchar(100) NOT NULL
);
GO

-- 1.3 Create Product
CREATE TABLE dbo.Product (
    ProductId int IDENTITY PRIMARY KEY,
    Sku nvarchar(30) NOT NULL UNIQUE,
    Name nvarchar(100) NOT NULL
);
GO

-- 1.4 Create PurchaseOrder
CREATE TABLE dbo.PurchaseOrder (
    POId int IDENTITY PRIMARY KEY,
    SupplierId int NOT NULL REFERENCES dbo.Supplier(SupplierId),
    WarehouseId int NOT NULL REFERENCES dbo.Warehouse(WarehouseId),
    Status varchar(10) NOT NULL DEFAULT 'Open'
        CHECK (Status IN ('Open', 'Cancelled'))
);
GO

-- 1.5 Create PurchaseOrderLine
CREATE TABLE dbo.PurchaseOrderLine (
    POId int NOT NULL REFERENCES dbo.PurchaseOrder(POId),
    ProductId int NOT NULL REFERENCES dbo.Product(ProductId),
    OrderedQty int NOT NULL CHECK (OrderedQty > 0),
    UnitPrice decimal(12,2) NOT NULL CHECK (UnitPrice >= 0),
    PRIMARY KEY (POId, ProductId)
);
GO

-- 1.6 Create Receipt
CREATE TABLE dbo.Receipt (
    ReceiptId int IDENTITY PRIMARY KEY,
    POId int NOT NULL REFERENCES dbo.PurchaseOrder(POId),
    Status varchar(10) NOT NULL CHECK (Status IN ('Draft', 'Posted')),
    ReceivedAtUtc datetime2(0) NOT NULL DEFAULT SYSUTCDATETIME(),
    UNIQUE (ReceiptId, POId)
);
GO

-- 1.7 Create ReceiptLine
CREATE TABLE dbo.ReceiptLine (
    ReceiptId int NOT NULL,
    POId int NOT NULL,
    ProductId int NOT NULL,
    ReceivedQty int NOT NULL CHECK (ReceivedQty > 0),
    PRIMARY KEY (ReceiptId, ProductId),
    FOREIGN KEY (ReceiptId, POId) REFERENCES dbo.Receipt(ReceiptId, POId),
    FOREIGN KEY (POId, ProductId)
        REFERENCES dbo.PurchaseOrderLine(POId, ProductId)
);
GO

-- 1.8 Create StockDispatch
CREATE TABLE dbo.StockDispatch (
    DispatchId int IDENTITY PRIMARY KEY,
    WarehouseId int NOT NULL REFERENCES dbo.Warehouse(WarehouseId),
    ProductId int NOT NULL REFERENCES dbo.Product(ProductId),
    Quantity int NOT NULL CHECK (Quantity > 0),
    Status varchar(10) NOT NULL CHECK (Status IN ('Draft', 'Posted'))
);
GO

-- SECTION 2: INSERT SAMPLE DATA
-- Check the OUTPUT after each insert that returns IDs.
-- For receipts, use the returned IDs and statuses, not the output row order.

-- 2.1 Supplier
INSERT dbo.Supplier (Name)
OUTPUT inserted.SupplierId, inserted.Name
VALUES (N'ABC Supplies');
GO

-- 2.2 Warehouse
INSERT dbo.Warehouse (Name)
OUTPUT inserted.WarehouseId, inserted.Name
VALUES (N'Main Warehouse'), (N'Backup Warehouse');
GO

-- 2.3 Product
INSERT dbo.Product (Sku, Name)
OUTPUT inserted.ProductId, inserted.Sku
VALUES (N'KB-01', N'Keyboard'), (N'MS-01', N'Mouse');
GO

-- 2.4 PurchaseOrder: example SupplierId = 1, Main WarehouseId = 1.
INSERT dbo.PurchaseOrder (SupplierId, WarehouseId, Status)
OUTPUT inserted.POId
VALUES (1, 1, 'Open');
GO

-- 2.5 PurchaseOrderLine: example POId = 1, Keyboard = 1, Mouse = 2.
INSERT dbo.PurchaseOrderLine (POId, ProductId, OrderedQty, UnitPrice)
VALUES (1, 1, 10, 25.00),
       (1, 2,  5, 12.00);
GO

-- 2.6 Receipt: two posted deliveries and one draft for the same PO.
INSERT dbo.Receipt (POId, Status)
OUTPUT inserted.ReceiptId, inserted.Status
VALUES (1, 'Posted'), (1, 'Posted'), (1, 'Draft');
GO

-- 2.7 ReceiptLine: use the IDs from step 6.
-- Here 1 and 2 are the posted receipts; 3 is the draft.
INSERT dbo.ReceiptLine (ReceiptId, POId, ProductId, ReceivedQty)
VALUES (1, 1, 1, 4),
       (2, 1, 1, 3),
       (3, 1, 1, 2);
GO

-- 2.8 StockDispatch: Main Warehouse, Keyboard.
INSERT dbo.StockDispatch (WarehouseId, ProductId, Quantity, Status)
VALUES (1, 1, 1, 'Posted'),
       (1, 1, 2, 'Posted');
GO

-- SECTION 3: THREE SIMPLE SELECT + JOIN QUERIES

-- 3.1 Har PO ka supplier aur warehouse dekho
SELECT po.POId, s.Name AS Supplier, w.Name AS Warehouse, po.Status
FROM dbo.PurchaseOrder AS po
JOIN dbo.Supplier AS s ON s.SupplierId = po.SupplierId
JOIN dbo.Warehouse AS w ON w.WarehouseId = po.WarehouseId;
GO

-- 3.2 Har PO mein kaunse products aur kitni quantity order hui?
SELECT pol.POId, p.Name AS Product, pol.OrderedQty, pol.UnitPrice
FROM dbo.PurchaseOrderLine AS pol
JOIN dbo.Product AS p ON p.ProductId = pol.ProductId;
GO

-- 3.3 Har posted delivery mein kitni quantity receive hui?
SELECT r.ReceiptId, r.POId, p.Name AS Product, rl.ReceivedQty
FROM dbo.Receipt AS r
JOIN dbo.ReceiptLine AS rl ON rl.ReceiptId = r.ReceiptId
JOIN dbo.Product AS p ON p.ProductId = rl.ProductId
WHERE r.Status = 'Posted'
ORDER BY r.ReceiptId;
GO

-- Expected on a fresh setup:
-- 3.1: ABC Supplies, Main Warehouse, Open.
-- 3.2: Keyboard (10 ordered) and Mouse (5 ordered).
-- 3.3: Two posted Keyboard deliveries (4 and 3); the draft (2) is excluded.
