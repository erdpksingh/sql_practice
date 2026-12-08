-- SQL Server interview reference | Generic practice examples
-- Setup: examples 1-8 use EcommerceMock.sql; examples 9-10 use PurchaseOrderMock.sql.
-- In SSMS, highlight ONE full example, including its USE and DECLARE lines, then press F5.
-- GO separates examples. Examples 1-10 are read-only.
-- Before running: say what one output row represents, predict the result, then verify it.

-- 1. Count orders for every customer, including customers with none.
-- COUNT(o.OrderId) ignores NULL; COUNT(*) would count the row preserved by LEFT JOIN.
-- Fresh seed: Ravi = 1. If you added Neha without an order, Neha = 0.
USE EcommerceMockDb;
SELECT c.CustomerId, c.Name, COUNT(o.OrderId) AS OrderCount
FROM dbo.Customer AS c
LEFT JOIN dbo.Orders AS o ON o.CustomerId = c.CustomerId
GROUP BY c.CustomerId, c.Name
ORDER BY c.CustomerId;
GO

-- 2. Find products that have never been ordered.
-- Add a practice product without an OrderItems row to test a positive match.
USE EcommerceMockDb;
SELECT p.ProductId, p.Name
FROM dbo.Product AS p
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.OrderItems AS oi
    WHERE oi.ProductId = p.ProductId
)
ORDER BY p.ProductId;
GO

-- 3. Find customers who spent more than 50 in total.
-- Use the price stored on the order line. HAVING filters the aggregate, not individual rows.
-- Fresh seed: Ravi = 62.00.
USE EcommerceMockDb;
SELECT c.CustomerId, c.Name, SUM(oi.Quantity * oi.UnitPrice) AS TotalSpend
FROM dbo.Customer AS c
JOIN dbo.Orders AS o ON o.CustomerId = c.CustomerId
JOIN dbo.OrderItems AS oi ON oi.OrderId = o.OrderId
GROUP BY c.CustomerId, c.Name
HAVING SUM(oi.Quantity * oi.UnitPrice) > 50
ORDER BY TotalSpend DESC, c.CustomerId;
GO

-- 4. Show every customer and their latest order, if any.
-- OrderId breaks timestamp ties. Put rn = 1 in ON to keep customers with no orders.
USE EcommerceMockDb;
;WITH RankedOrders AS (
    SELECT OrderId, CustomerId, OrderDate,
           ROW_NUMBER() OVER (
               PARTITION BY CustomerId
               ORDER BY OrderDate DESC, OrderId DESC
           ) AS rn
    FROM dbo.Orders
)
SELECT c.CustomerId, c.Name, r.OrderId, r.OrderDate
FROM dbo.Customer AS c
LEFT JOIN RankedOrders AS r ON r.CustomerId = c.CustomerId AND r.rn = 1
ORDER BY c.CustomerId;
GO

-- 5. Find orders placed on a given UTC day.
-- Keep functions off OrderDate so the predicate can use a suitable index.
-- Set @Day to the seed date if the orders were inserted on another day.
-- Consider an index on (OrderDate, OrderId); compare the actual plan and logical reads.
-- SQL Server may still choose a scan on a tiny sample table.
USE EcommerceMockDb;
DECLARE @Day DATE = CONVERT(DATE, SYSUTCDATETIME());

SELECT OrderId, CustomerId, OrderDate
FROM dbo.Orders
WHERE OrderDate >= @Day
  AND OrderDate < DATEADD(DAY, 1, @Day)
ORDER BY OrderDate, OrderId;
GO

-- 6. Show every customer's order count for a given day, including zero.
-- Unlike example 5, put the date condition in ON so unmatched customers survive.
USE EcommerceMockDb;
DECLARE @Day DATE = CONVERT(DATE, SYSUTCDATETIME());

SELECT c.CustomerId, c.Name, COUNT(o.OrderId) AS OrdersOnDay
FROM dbo.Customer AS c
LEFT JOIN dbo.Orders AS o
    ON o.CustomerId = c.CustomerId
   AND o.OrderDate >= @Day
   AND o.OrderDate < DATEADD(DAY, 1, @Day)
GROUP BY c.CustomerId, c.Name
ORDER BY c.CustomerId;
GO

-- 7. Paginate newest orders with deterministic ordering.
-- Change OFFSET to 10 for page 2. Add more sample orders to see that page.
-- The unique OrderId tie-breaker fixes equal timestamps, not shifting pages from live inserts.
USE EcommerceMockDb;
SELECT OrderId, CustomerId, OrderDate
FROM dbo.Orders
ORDER BY OrderDate DESC, OrderId DESC
OFFSET 0 ROWS FETCH NEXT 10 ROWS ONLY;
GO

-- 8. Count orders and items without multiplying the order count.
-- One order with two product lines is still ONE order (and 3 units in the sample).
USE EcommerceMockDb;
;WITH UnitsPerOrder AS (
    SELECT OrderId, SUM(CONVERT(BIGINT, Quantity)) AS Units
    FROM dbo.OrderItems
    GROUP BY OrderId
)
SELECT c.CustomerId, c.Name, COUNT(o.OrderId) AS OrderCount,
       COALESCE(SUM(u.Units), 0) AS UnitsOrdered
FROM dbo.Customer AS c
LEFT JOIN dbo.Orders AS o ON o.CustomerId = c.CustomerId
LEFT JOIN UnitsPerOrder AS u ON u.OrderId = o.OrderId
GROUP BY c.CustomerId, c.Name
ORDER BY c.CustomerId;
GO

-- 9. Find pending quantity on each non-cancelled purchase order line.
-- Only posted receipts count. Missing receipts should give zero received.
-- Fresh seed: Keyboard 10 ordered, 7 received, 3 pending. Mouse 5, 0, 5.
USE PurchaseOrderMockDb;
;WITH PostedReceipts AS (
    SELECT rl.POId, rl.ProductId, SUM(CONVERT(BIGINT, rl.ReceivedQty)) AS Received
    FROM dbo.ReceiptLine AS rl
    JOIN dbo.Receipt AS r ON r.ReceiptId = rl.ReceiptId
    WHERE r.Status = 'Posted'
    GROUP BY rl.POId, rl.ProductId
)
SELECT pol.POId, p.Name, pol.OrderedQty,
       COALESCE(pr.Received, 0) AS ReceivedQty,
       pol.OrderedQty - COALESCE(pr.Received, 0) AS PendingQty
FROM dbo.PurchaseOrderLine AS pol
JOIN dbo.PurchaseOrder AS po ON po.POId = pol.POId
JOIN dbo.Product AS p ON p.ProductId = pol.ProductId
LEFT JOIN PostedReceipts AS pr ON pr.POId = pol.POId AND pr.ProductId = pol.ProductId
WHERE po.Status <> 'Cancelled'
ORDER BY pol.POId, pol.ProductId;
GO

-- 10. Show stock on hand, including zero-stock warehouse/product pairs.
-- UNION ALL preserves both movements if quantities happen to be equal.
-- Do not join receipt rows directly to dispatch rows; two of each would become four rows.
-- Fresh seed: Main Warehouse / Keyboard = 4; other pairs = 0.
USE PurchaseOrderMockDb;
;WITH Movements AS (
    SELECT po.WarehouseId, rl.ProductId, CONVERT(BIGINT, rl.ReceivedQty) AS Qty
    FROM dbo.ReceiptLine AS rl
    JOIN dbo.Receipt AS r ON r.ReceiptId = rl.ReceiptId
    JOIN dbo.PurchaseOrder AS po ON po.POId = r.POId
    WHERE r.Status = 'Posted'

    UNION ALL

    SELECT WarehouseId, ProductId, -CONVERT(BIGINT, Quantity)
    FROM dbo.StockDispatch
    WHERE Status = 'Posted'
), Stock AS (
    SELECT WarehouseId, ProductId, SUM(Qty) AS StockOnHand
    FROM Movements
    GROUP BY WarehouseId, ProductId
)
SELECT w.Name AS Warehouse, p.Name AS Product,
       COALESCE(s.StockOnHand, 0) AS StockOnHand
FROM dbo.Warehouse AS w
CROSS JOIN dbo.Product AS p
LEFT JOIN Stock AS s ON s.WarehouseId = w.WarehouseId AND s.ProductId = p.ProductId
ORDER BY w.WarehouseId, p.ProductId;
GO

-- 11. Transaction template: order header and items must save together.
-- Template only. Uncomment and replace the two example comments with real INSERTs.
-- Test in a practice database: make the item insert fail a foreign key and verify
-- that the order header does not remain. Use generated IDs within the same batch.
/*
USE EcommerceMockDb;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRAN;

    -- INSERT the order header and capture the new OrderId with SCOPE_IDENTITY().
    -- INSERT the order items using that OrderId and the saved unit price.

    COMMIT;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK;
    THROW;
END CATCH;
*/
