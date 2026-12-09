-- Smart Car Showroom Management System
-- Views
-- Run after transactions.sql. Role permissions on these views are given in 04_SQL/rbac.sql.
--
-- Note: a normal SQL Server view does not store any data. It is a saved SELECT, and every
-- time we query it SQL Server puts the view definition into our query and runs it on the
-- base tables. So a view makes queries shorter and safer, but not automatically faster.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO


-- View 01: Available_Vehicles_View
-- Who: sales consultants (and everyone else)
-- Cars that can be sold right now. PurchaseCost and profit margin are NOT included,
-- so consultants can never see what the showroom paid for a car.
CREATE OR ALTER VIEW Available_Vehicles_View
AS
SELECT v.VehicleID,
       v.VIN,
       cm.Make,
       cm.ModelName,
       cm.Variant,
       cm.BodyType,
       cm.FuelType,
       v.Colour,
       v.ManufactureYear,
       v.Mileage,
       v.VehicleCondition,
       v.SellingPrice,
       v.BranchID,
       b.BranchName,
       b.City,
       v.StockInDate,
       DATEDIFF(DAY, v.StockInDate, GETDATE()) AS DaysInStock
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
JOIN Branches b ON b.BranchID = v.BranchID
WHERE v.VehicleStatus = 'Available';
GO


-- View 02: Consultant_Lead_View
-- Who: sales consultants and the admin
-- Every lead with customer contact details, the consultant, the last activity and how
-- many days the lead has been open.
CREATE OR ALTER VIEW Consultant_Lead_View
AS
SELECT i.InquiryID,
       i.InquiryDate,
       i.InquiryType,
       i.InquirySource,
       i.Priority,
       i.InquiryStatus,
       c.CustomerID,
       c.FullName AS CustomerName,
       c.Phone AS CustomerPhone,
       i.BranchID,
       b.BranchName,
       cm.Make + ' ' + cm.ModelName AS InterestedModel,
       i.ConsultantID,
       u.FullName AS ConsultantName,
       u.Username AS ConsultantUsername,
       (SELECT MAX(ca.ActivityDate) FROM Consultant_Activities ca WHERE ca.InquiryID = i.InquiryID) AS LastActivity,
       DATEDIFF(DAY, i.InquiryDate, GETDATE()) AS DaysOpen
FROM Inquiries i
JOIN Customers c ON c.CustomerID = i.CustomerID
JOIN Branches b ON b.BranchID = i.BranchID
LEFT JOIN Car_Models cm ON cm.CarModelID = i.CarModelID
LEFT JOIN Sales_Consultants sc ON sc.ConsultantID = i.ConsultantID
LEFT JOIN Users u ON u.UserID = sc.UserID;
GO


-- View 03: Finance_Summary_View
-- Who: finance officers and the admin only (restricted financial information)
-- Income, refunds and expenses for every branch and month.
CREATE OR ALTER VIEW Finance_Summary_View
AS
SELECT b.BranchID,
       b.BranchName,
       m.YearNo,
       m.MonthNo,
       ISNULL((SELECT SUM(p.Amount)
               FROM Payments p
               JOIN Bookings bk ON bk.BookingID = p.BookingID
               JOIN Vehicles v ON v.VehicleID = bk.VehicleID
               WHERE v.BranchID = b.BranchID AND p.PaymentType <> 'Refund'
                 AND YEAR(p.PaymentDate) = m.YearNo AND MONTH(p.PaymentDate) = m.MonthNo), 0) AS Income,
       ISNULL((SELECT SUM(p.Amount)
               FROM Payments p
               JOIN Bookings bk ON bk.BookingID = p.BookingID
               JOIN Vehicles v ON v.VehicleID = bk.VehicleID
               WHERE v.BranchID = b.BranchID AND p.PaymentType = 'Refund'
                 AND YEAR(p.PaymentDate) = m.YearNo AND MONTH(p.PaymentDate) = m.MonthNo), 0) AS Refunds,
       ISNULL((SELECT SUM(e.Amount)
               FROM Expenses e
               WHERE e.BranchID = b.BranchID
                 AND YEAR(e.ExpenseDate) = m.YearNo AND MONTH(e.ExpenseDate) = m.MonthNo), 0) AS Expenses,
       b.MonthlyBudget
FROM Branches b
CROSS JOIN (SELECT YEAR(PaymentDate) AS YearNo, MONTH(PaymentDate) AS MonthNo FROM Payments
            UNION
            SELECT YEAR(ExpenseDate), MONTH(ExpenseDate) FROM Expenses) m;
GO


-- View 04: Workshop_Job_View
-- Who: workshop managers and the admin
-- Service jobs with customer, car, workshop, parts cost and an overdue flag.
CREATE OR ALTER VIEW Workshop_Job_View
AS
SELECT sj.ServiceJobID,
       sj.CreatedAt,
       sj.DueDate,
       sj.CompletedAt,
       sj.JobDescription,
       sj.JobPriority,
       sj.JobStatus,
       sj.ServiceCharge,
       c.FullName AS CustomerName,
       c.Phone AS CustomerPhone,
       ISNULL(v.VIN, sj.VehicleRegNo) AS Vehicle,
       sj.WorkshopID,
       w.WorkshopName,
       w.BranchID,
       ISNULL((SELECT SUM(t.Quantity * p.UnitPrice)
               FROM Inventory_Transactions t
               JOIN Part_Stock ps ON ps.StockID = t.StockID
               JOIN Parts p ON p.PartID = ps.PartID
               WHERE t.ServiceJobID = sj.ServiceJobID AND t.TransactionType = 'Issue'), 0) AS PartsCost,
       CASE WHEN sj.JobStatus NOT IN ('Completed', 'Cancelled') AND sj.DueDate < CAST(GETDATE() AS DATE)
            THEN 'Yes' ELSE 'No' END AS IsOverdue
FROM Service_Jobs sj
JOIN Customers c ON c.CustomerID = sj.CustomerID
LEFT JOIN Vehicles v ON v.VehicleID = sj.VehicleID
LEFT JOIN Workshops w ON w.WorkshopID = sj.WorkshopID;
GO


-- View 05: Branch_Inventory_View
-- Who: inventory managers and the admin
-- Car stock and parts stock of every branch (stock value uses purchase cost, so this
-- view is not given to sales consultants).
CREATE OR ALTER VIEW Branch_Inventory_View
AS
SELECT b.BranchID,
       b.BranchName,
       b.City,
       (SELECT COUNT(*) FROM Vehicles v WHERE v.BranchID = b.BranchID AND v.VehicleStatus = 'Available') AS AvailableCars,
       (SELECT COUNT(*) FROM Vehicles v WHERE v.BranchID = b.BranchID AND v.VehicleStatus = 'Reserved') AS ReservedCars,
       (SELECT COUNT(*) FROM Vehicles v WHERE v.BranchID = b.BranchID AND v.VehicleStatus = 'Sold') AS SoldNotDelivered,
       (SELECT ISNULL(SUM(v.PurchaseCost), 0) FROM Vehicles v
        WHERE v.BranchID = b.BranchID AND v.VehicleStatus IN ('Available', 'Reserved')) AS CarStockValue,
       (SELECT ISNULL(AVG(DATEDIFF(DAY, v.StockInDate, GETDATE())), 0) FROM Vehicles v
        WHERE v.BranchID = b.BranchID AND v.VehicleStatus = 'Available') AS AvgDaysInStock,
       (SELECT ISNULL(SUM(ps.Quantity), 0) FROM Part_Stock ps WHERE ps.BranchID = b.BranchID) AS PartsInStock,
       (SELECT COUNT(*) FROM Part_Stock ps WHERE ps.BranchID = b.BranchID AND ps.Quantity <= ps.ReorderLevel) AS LowStockParts
FROM Branches b;
GO


-- View 06: Vehicle_Profit_View
-- Who: admin and finance only. Purchase cost and margin of every car.
CREATE OR ALTER VIEW Vehicle_Profit_View
AS
SELECT v.VehicleID,
       v.VIN,
       cm.Make + ' ' + cm.ModelName AS CarModel,
       v.BranchID,
       v.VehicleStatus,
       v.PurchaseCost,
       v.SellingPrice,
       v.SellingPrice - v.PurchaseCost AS ExpectedMargin,
       bk.SalePrice - bk.DiscountAmount AS ActualSalePrice,
       bk.SalePrice - bk.DiscountAmount - v.PurchaseCost AS ActualMargin
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
LEFT JOIN Bookings bk ON bk.VehicleID = v.VehicleID AND bk.BookingStatus <> 'Cancelled';
GO


-- View 07: Sales_Report_View
-- Who: admin and finance (MIS report: sales by branch and model, booking to delivery time)
CREATE OR ALTER VIEW Sales_Report_View
AS
SELECT bk.BookingID,
       bk.BookingDate,
       bk.DeliveryDate,
       DATEDIFF(DAY, bk.BookingDate, bk.DeliveryDate) AS DaysToDeliver,
       bk.BookingStatus,
       v.BranchID,
       b.BranchName,
       cm.Make,
       cm.ModelName,
       bk.SalePrice,
       bk.DiscountAmount,
       bk.SalePrice - bk.DiscountAmount AS NetPrice,
       i.ConsultantID,
       u.FullName AS ConsultantName
FROM Bookings bk
JOIN Vehicles v ON v.VehicleID = bk.VehicleID
JOIN Branches b ON b.BranchID = v.BranchID
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
JOIN Inquiries i ON i.InquiryID = bk.InquiryID
LEFT JOIN Sales_Consultants sc ON sc.ConsultantID = i.ConsultantID
LEFT JOIN Users u ON u.UserID = sc.UserID;
GO


-- View 08: Approval_Workflow_View
-- Who: admin and finance. Every request with who asked, the last decision and how long it took.
CREATE OR ALTER VIEW Approval_Workflow_View
AS
SELECT ar.RequestID,
       ar.RequestType,
       ar.RequestStatus,
       ar.RequestDate,
       ru.FullName AS RequestedBy,
       ar.Amount,
       ar.Reason,
       h.ActionDate AS DecisionDate,
       au.FullName AS DecidedBy,
       h.Remarks,
       DATEDIFF(HOUR, ar.RequestDate, h.ActionDate) AS HoursToDecide
FROM Approval_Requests ar
JOIN Users ru ON ru.UserID = ar.RequestedBy
LEFT JOIN Approval_History h ON h.RequestID = ar.RequestID AND h.Action IN ('Approved', 'Rejected')
LEFT JOIN Users au ON au.UserID = h.ActionBy;
GO


-- View 09: Low_Stock_Parts_View (WITH CHECK OPTION)
-- Who: inventory managers. Parts at or below the reorder level.
-- WITH CHECK OPTION: an update through this view cannot move a row out of the view
-- (for example, it cannot set a quantity above the reorder level by mistake).
CREATE OR ALTER VIEW Low_Stock_Parts_View
AS
SELECT ps.StockID, ps.PartID, ps.BranchID, ps.Quantity, ps.ReorderLevel
FROM Part_Stock ps
WHERE ps.Quantity <= ps.ReorderLevel
WITH CHECK OPTION;
GO


-- View 10: Vehicle_Basic_View
-- Who: sales consultants and workshop managers. Basic details of every car (any status)
-- so they can show test drives, bookings and service jobs. Again no cost or margin.
CREATE OR ALTER VIEW Vehicle_Basic_View
AS
SELECT v.VehicleID,
       v.VIN,
       cm.Make,
       cm.ModelName,
       cm.Variant,
       v.Colour,
       v.ManufactureYear,
       v.VehicleStatus,
       v.SellingPrice,
       v.BranchID
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID;
GO


-- Quick test of every view
SELECT TOP 5 VehicleID, Make, ModelName, Colour, SellingPrice, BranchName, DaysInStock
FROM Available_Vehicles_View ORDER BY DaysInStock DESC;

-- leads of the consultants
SELECT TOP 5 InquiryID, CustomerName, InquiryStatus, ConsultantName, LastActivity, DaysOpen
FROM Consultant_Lead_View WHERE InquiryStatus NOT IN ('Delivered', 'Lost') ORDER BY DaysOpen DESC;

-- monthly income, refunds and expenses
SELECT BranchName, YearNo, MonthNo, Income, Refunds, Expenses
FROM Finance_Summary_View WHERE YearNo = 2026 AND MonthNo = 9 ORDER BY BranchName;

-- workshop jobs
SELECT ServiceJobID, CustomerName, Vehicle, JobStatus, PartsCost, IsOverdue
FROM Workshop_Job_View WHERE JobStatus NOT IN ('Completed', 'Cancelled');

-- stock of every branch
SELECT * FROM Branch_Inventory_View;

-- profit margin of cars
SELECT TOP 5 VIN, CarModel, VehicleStatus, PurchaseCost, SellingPrice, ExpectedMargin, ActualMargin
FROM Vehicle_Profit_View WHERE ActualSalePrice IS NOT NULL;

-- sales by branch
SELECT BranchName, COUNT(*) AS CarsSold, SUM(NetPrice) AS SalesValue, AVG(DaysToDeliver) AS AvgDaysToDeliver
FROM Sales_Report_View WHERE BookingStatus <> 'Cancelled' GROUP BY BranchName;

-- approval requests and decision time
SELECT RequestID, RequestType, RequestStatus, RequestedBy, DecidedBy, HoursToDecide FROM Approval_Workflow_View;

-- parts that need reordering
SELECT * FROM Low_Stock_Parts_View;

-- basic details of cars that are not available
SELECT TOP 5 VehicleID, VIN, Make, ModelName, VehicleStatus FROM Vehicle_Basic_View WHERE VehicleStatus <> 'Available';
GO

-- WITH CHECK OPTION test: this update would take the row out of the view, so it fails
BEGIN TRY
    UPDATE Low_Stock_Parts_View SET Quantity = 100
    WHERE StockID = (SELECT TOP 1 StockID FROM Low_Stock_Parts_View);
END TRY
BEGIN CATCH
    SELECT 'Blocked by CHECK OPTION' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- all views in the database
SELECT TABLE_NAME AS ViewName FROM INFORMATION_SCHEMA.VIEWS ORDER BY TABLE_NAME;
GO
