-- Smart Car Showroom Management System
-- Queries: CRUD operations and queries for inquiries, bookings, inventory, workshops and finance.
-- Run after ddl.sql and dml.sql. Sections can also be run one by one in SSMS.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO


-- 1. Customers (CRUD)

-- create
INSERT INTO Customers (FullName, CNIC, Phone, Email, Address, City)
VALUES ('Test CRUD Customer', '42101-9876543-1', '0312-9998887', 'crud.test@gmail.com', 'House 5, Street 2, Karachi', 'Karachi');

-- keep the ID of the new customer
DECLARE @newCustomerID INT = SCOPE_IDENTITY();

-- read
SELECT CustomerID, FullName, CNIC, Phone, City
FROM Customers
WHERE CustomerID = @newCustomerID;

-- update
UPDATE Customers
SET Phone = '0312-1112223', Address = 'House 9, Street 4, Karachi'
WHERE CustomerID = @newCustomerID;

-- check the updated row
SELECT CustomerID, FullName, Phone, Address
FROM Customers
WHERE CustomerID = @newCustomerID;

-- delete
DELETE FROM Customers
WHERE CustomerID = @newCustomerID;

-- check that the row is gone
SELECT COUNT(*) AS RowsLeft
FROM Customers
WHERE CustomerID = @newCustomerID;
GO

-- search a customer by phone or name
SELECT CustomerID, FullName, Phone, City
FROM Customers
WHERE Phone LIKE '0300%' OR FullName LIKE '%Khan%';
GO


-- 2. Constraint tests (each one should fail with an error message)

-- duplicate VIN
BEGIN TRY
    INSERT INTO Vehicles (CarModelID, BranchID, VIN, Colour, ManufactureYear, PurchaseCost, SellingPrice)
    SELECT TOP 1 CarModelID, BranchID, VIN, 'White', 2026, 5000000, 5500000
    FROM Vehicles;
END TRY
BEGIN CATCH
    SELECT 'Duplicate VIN rejected' AS Test, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- duplicate CNIC
BEGIN TRY
    INSERT INTO Customers (FullName, CNIC, Phone)
    SELECT TOP 1 'Copy Customer', CNIC, '0399-0000001'
    FROM Customers;
END TRY
BEGIN CATCH
    SELECT 'Duplicate CNIC rejected' AS Test, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- wrong CNIC format
BEGIN TRY
    INSERT INTO Customers (FullName, CNIC, Phone)
    VALUES ('Wrong CNIC', '123456789', '0399-0000002');
END TRY
BEGIN CATCH
    SELECT 'Wrong CNIC format rejected' AS Test, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- negative parts stock
BEGIN TRY
    UPDATE Part_Stock
    SET Quantity = Quantity - 1000
    WHERE StockID = 1;
END TRY
BEGIN CATCH
    SELECT 'Negative stock rejected' AS Test, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- invalid vehicle status
BEGIN TRY
    UPDATE Vehicles
    SET VehicleStatus = 'Lost'
    WHERE VehicleID = 1;
END TRY
BEGIN CATCH
    SELECT 'Invalid status rejected' AS Test, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- second live booking for a car that already has a confirmed booking
BEGIN TRY
    DECLARE @bookedVehicle INT = (SELECT TOP 1 VehicleID FROM Bookings WHERE BookingStatus = 'Confirmed');
    DECLARE @freeInquiry INT = (SELECT TOP 1 i.InquiryID FROM Inquiries i
                                WHERE NOT EXISTS (SELECT 1 FROM Bookings b WHERE b.InquiryID = i.InquiryID));

    INSERT INTO Bookings (InquiryID, VehicleID, SalePrice)
    VALUES (@freeInquiry, @bookedVehicle, 5000000);
END TRY
BEGIN CATCH
    SELECT 'Double booking rejected' AS Test, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- discount bigger than the price
BEGIN TRY
    UPDATE Bookings
    SET DiscountAmount = SalePrice + 1
    WHERE BookingID = 1;
END TRY
BEGIN CATCH
    SELECT 'Invalid discount rejected' AS Test, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- foreign key: inquiry for a customer that does not exist
BEGIN TRY
    INSERT INTO Inquiries (CustomerID, BranchID, InquiryType)
    VALUES (999999, 1, 'Purchase');
END TRY
BEGIN CATCH
    SELECT 'Missing customer rejected' AS Test, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO


-- 3. Inquiries

-- all open leads with customer, branch, model and consultant
SELECT i.InquiryID, c.FullName AS Customer, b.BranchName,
       cm.Make + ' ' + cm.ModelName AS CarModel, u.FullName AS Consultant,
       i.InquiryType, i.Priority, i.InquiryStatus, i.InquiryDate
FROM Inquiries i
JOIN Customers c ON c.CustomerID = i.CustomerID
JOIN Branches b ON b.BranchID = i.BranchID
LEFT JOIN Car_Models cm ON cm.CarModelID = i.CarModelID
LEFT JOIN Sales_Consultants sc ON sc.ConsultantID = i.ConsultantID
LEFT JOIN Users u ON u.UserID = sc.UserID
WHERE i.InquiryStatus NOT IN ('Delivered', 'Lost')
ORDER BY CASE i.Priority WHEN 'Hot' THEN 1 WHEN 'Warm' THEN 2 ELSE 3 END, i.InquiryDate;
GO

-- new leads that are not assigned to any consultant yet
SELECT i.InquiryID, c.FullName, c.Phone, i.BranchID, i.InquiryDate
FROM Inquiries i
JOIN Customers c ON c.CustomerID = i.CustomerID
WHERE i.ConsultantID IS NULL AND i.InquiryStatus = 'New';
GO

-- number of inquiries in each status
SELECT InquiryStatus, COUNT(*) AS TotalInquiries
FROM Inquiries
GROUP BY InquiryStatus
ORDER BY TotalInquiries DESC;
GO

-- move an inquiry to the next status (and put it back so the demo data stays the same)
UPDATE Inquiries SET InquiryStatus = 'Contacted' WHERE InquiryID = 26 AND InquiryStatus = 'New';
SELECT InquiryID, InquiryStatus FROM Inquiries WHERE InquiryID = 26;
UPDATE Inquiries SET InquiryStatus = 'New' WHERE InquiryID = 26;
GO

-- consultant activity history for one lead
SELECT ca.InquiryID, u.FullName AS Consultant, ca.ActivityType, ca.ActivityDate, ca.Notes
FROM Consultant_Activities ca
JOIN Sales_Consultants sc ON sc.ConsultantID = ca.ConsultantID
JOIN Users u ON u.UserID = sc.UserID
WHERE ca.InquiryID = 10
ORDER BY ca.ActivityDate;
GO

-- lead response time in hours (inquiry time to first call)
SELECT i.InquiryID, i.InquiryDate,
       MIN(ca.ActivityDate) AS FirstContact,
       DATEDIFF(HOUR, i.InquiryDate, MIN(ca.ActivityDate)) AS ResponseHours
FROM Inquiries i
JOIN Consultant_Activities ca ON ca.InquiryID = i.InquiryID
WHERE ca.ActivityType = 'Call'
GROUP BY i.InquiryID, i.InquiryDate
ORDER BY ResponseHours DESC;
GO


-- 4. Sales consultants

-- consultants with their branch, status and number of active leads
SELECT sc.ConsultantID, u.FullName, b.BranchName, sc.Specialization, sc.ConsultantStatus,
       COUNT(i.InquiryID) AS ActiveLeads
FROM Sales_Consultants sc
JOIN Users u ON u.UserID = sc.UserID
JOIN Branches b ON b.BranchID = u.BranchID
LEFT JOIN Inquiries i ON i.ConsultantID = sc.ConsultantID
                     AND i.InquiryStatus NOT IN ('Delivered', 'Lost')
GROUP BY sc.ConsultantID, u.FullName, b.BranchName, sc.Specialization, sc.ConsultantStatus
ORDER BY b.BranchName, ActiveLeads;
GO

-- sales performance: completed sales and sales value per consultant
SELECT u.FullName AS Consultant, COUNT(bk.BookingID) AS CarsSold,
       SUM(bk.SalePrice - bk.DiscountAmount) AS SalesValue
FROM Bookings bk
JOIN Inquiries i ON i.InquiryID = bk.InquiryID
JOIN Sales_Consultants sc ON sc.ConsultantID = i.ConsultantID
JOIN Users u ON u.UserID = sc.UserID
WHERE bk.BookingStatus <> 'Cancelled'
GROUP BY u.FullName
ORDER BY SalesValue DESC;
GO


-- 5. Vehicle inventory

-- available cars in one branch (what a consultant sees, without purchase cost)
SELECT v.VehicleID, cm.Make, cm.ModelName, cm.Variant, v.Colour, v.ManufactureYear, v.VIN, v.SellingPrice
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
WHERE v.BranchID = 1 AND v.VehicleStatus = 'Available'
ORDER BY cm.Make, cm.ModelName;
GO

-- stock count by branch and status
SELECT b.BranchName, v.VehicleStatus, COUNT(*) AS TotalVehicles
FROM Vehicles v
JOIN Branches b ON b.BranchID = v.BranchID
GROUP BY b.BranchName, v.VehicleStatus
ORDER BY b.BranchName, v.VehicleStatus;
GO

-- stock ageing: how many days available cars have been waiting in stock
SELECT v.VehicleID, cm.Make + ' ' + cm.ModelName AS CarModel, b.BranchName, v.StockInDate,
       DATEDIFF(DAY, v.StockInDate, GETDATE()) AS DaysInStock
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
JOIN Branches b ON b.BranchID = v.BranchID
WHERE v.VehicleStatus = 'Available'
ORDER BY DaysInStock DESC;
GO

-- search vehicles by make, model and status
SELECT v.VehicleID, cm.Make, cm.ModelName, v.Colour, v.VehicleStatus, v.BranchID
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
WHERE cm.Make = 'Honda' AND v.VehicleStatus IN ('Available', 'Reserved');
GO

-- add, update and delete a vehicle (CRUD)
INSERT INTO Vehicles (CarModelID, BranchID, VIN, Colour, ManufactureYear, PurchaseCost, SellingPrice)
VALUES (8, 5, 'MA3ALTEST00000001', 'Super White', 2026, 2950000, 3200000);

-- update its colour
UPDATE Vehicles SET Colour = 'Silver Metallic' WHERE VIN = 'MA3ALTEST00000001';

-- check the change
SELECT VehicleID, VIN, Colour, VehicleStatus FROM Vehicles WHERE VIN = 'MA3ALTEST00000001';

-- delete the test car
DELETE FROM Vehicles WHERE VIN = 'MA3ALTEST00000001';
GO


-- 6. Bookings

-- booking history with customer, car and amount still to be paid (refunds are taken away from paid)
SELECT bk.BookingID, c.FullName AS Customer, cm.Make + ' ' + cm.ModelName AS CarModel, v.VIN,
       bk.SalePrice, bk.DiscountAmount, bk.SalePrice - bk.DiscountAmount AS NetPrice,
       ISNULL(SUM(CASE WHEN p.PaymentType = 'Refund' THEN -p.Amount ELSE p.Amount END), 0) AS Paid,
       CASE WHEN bk.BookingStatus = 'Cancelled' THEN 0
            ELSE bk.SalePrice - bk.DiscountAmount - ISNULL(SUM(CASE WHEN p.PaymentType = 'Refund' THEN -p.Amount ELSE p.Amount END), 0)
       END AS Balance,
       bk.BookingStatus
FROM Bookings bk
JOIN Inquiries i ON i.InquiryID = bk.InquiryID
JOIN Customers c ON c.CustomerID = i.CustomerID
JOIN Vehicles v ON v.VehicleID = bk.VehicleID
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
LEFT JOIN Payments p ON p.BookingID = bk.BookingID
GROUP BY bk.BookingID, c.FullName, cm.Make, cm.ModelName, v.VIN, bk.SalePrice, bk.DiscountAmount, bk.BookingStatus
ORDER BY bk.BookingID;
GO

-- booking to delivery time in days
SELECT bk.BookingID, bk.BookingDate, bk.DeliveryDate,
       DATEDIFF(DAY, bk.BookingDate, bk.DeliveryDate) AS DaysToDeliver
FROM Bookings bk
WHERE bk.DeliveryDate IS NOT NULL;
GO

-- reserved cars and who they are reserved for
SELECT v.VIN, cm.Make + ' ' + cm.ModelName AS CarModel, c.FullName AS ReservedFor, bk.BookingDate
FROM Vehicles v
JOIN Bookings bk ON bk.VehicleID = v.VehicleID AND bk.BookingStatus = 'Confirmed'
JOIN Inquiries i ON i.InquiryID = bk.InquiryID
JOIN Customers c ON c.CustomerID = i.CustomerID
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
WHERE v.VehicleStatus = 'Reserved';
GO


-- 7. Spare parts and accessories

-- parts below their reorder level (low-stock alert)
SELECT b.BranchName, p.PartNumber, p.PartName, p.Category, ps.Quantity, ps.ReorderLevel
FROM Part_Stock ps
JOIN Parts p ON p.PartID = ps.PartID
JOIN Branches b ON b.BranchID = ps.BranchID
WHERE ps.Quantity <= ps.ReorderLevel
ORDER BY ps.Quantity;
GO

-- accessories with their type and stock in every branch
SELECT p.PartName, a.AccessoryType, a.WarrantyMonths, b.BranchName, ps.Quantity
FROM Accessories a
JOIN Parts p ON p.PartID = a.PartID
JOIN Part_Stock ps ON ps.PartID = p.PartID
JOIN Branches b ON b.BranchID = ps.BranchID
ORDER BY p.PartName, b.BranchName;
GO

-- parts issued vs procured in each branch
SELECT b.BranchName,
       SUM(CASE WHEN t.TransactionType = 'Procurement' THEN t.Quantity ELSE 0 END) AS Procured,
       SUM(CASE WHEN t.TransactionType = 'Issue' THEN t.Quantity ELSE 0 END) AS Issued
FROM Inventory_Transactions t
JOIN Part_Stock ps ON ps.StockID = t.StockID
JOIN Branches b ON b.BranchID = ps.BranchID
GROUP BY b.BranchName;
GO


-- 8. Workshops and service jobs

-- workshop load: active jobs compared with the bay capacity
SELECT w.WorkshopName, b.City, w.BayCapacity,
       COUNT(sj.ServiceJobID) AS ActiveJobs,
       w.BayCapacity - COUNT(sj.ServiceJobID) AS FreeBays
FROM Workshops w
JOIN Branches b ON b.BranchID = w.BranchID
LEFT JOIN Service_Jobs sj ON sj.WorkshopID = w.WorkshopID
                         AND sj.JobStatus IN ('Assigned', 'In Progress')
GROUP BY w.WorkshopName, b.City, w.BayCapacity
ORDER BY FreeBays;
GO

-- urgent or overdue jobs that are not finished yet
SELECT sj.ServiceJobID, c.FullName AS Customer, ISNULL(v.VIN, sj.VehicleRegNo) AS Vehicle,
       sj.JobDescription, sj.JobPriority, sj.JobStatus, sj.DueDate
FROM Service_Jobs sj
JOIN Customers c ON c.CustomerID = sj.CustomerID
LEFT JOIN Vehicles v ON v.VehicleID = sj.VehicleID
WHERE sj.JobStatus NOT IN ('Completed', 'Cancelled')
  AND (sj.JobPriority = 'Urgent' OR sj.DueDate < CAST(GETDATE() AS DATE))
ORDER BY sj.DueDate;
GO

-- parts used on each completed job
SELECT sj.ServiceJobID, p.PartName, t.Quantity, p.UnitPrice * t.Quantity AS PartsCost
FROM Inventory_Transactions t
JOIN Part_Stock ps ON ps.StockID = t.StockID
JOIN Parts p ON p.PartID = ps.PartID
JOIN Service_Jobs sj ON sj.ServiceJobID = t.ServiceJobID
WHERE t.TransactionType = 'Issue'
ORDER BY sj.ServiceJobID;
GO

-- job statistics by status and priority
SELECT JobStatus, JobPriority, COUNT(*) AS TotalJobs, SUM(ServiceCharge) AS TotalCharges
FROM Service_Jobs
GROUP BY JobStatus, JobPriority
ORDER BY JobStatus;
GO


-- 9. Finance

-- payments with invoice numbers
SELECT p.PaymentID, inv.InvoiceNumber, p.BookingID, p.Amount, p.PaymentType, p.PaymentMethod, p.PaymentDate
FROM Payments p
LEFT JOIN Invoices inv ON inv.PaymentID = p.PaymentID
ORDER BY p.PaymentDate;
GO

-- total received by payment method
SELECT PaymentMethod, COUNT(*) AS Payments, SUM(Amount) AS TotalAmount
FROM Payments
WHERE PaymentType <> 'Refund'
GROUP BY PaymentMethod;
GO

-- monthly sales income
SELECT YEAR(PaymentDate) AS SaleYear, MONTH(PaymentDate) AS SaleMonth, SUM(Amount) AS Income
FROM Payments
WHERE PaymentType <> 'Refund'
GROUP BY YEAR(PaymentDate), MONTH(PaymentDate)
ORDER BY SaleYear, SaleMonth;
GO

-- expenses by branch and category
SELECT b.BranchName, e.Category, SUM(e.Amount) AS TotalExpense
FROM Expenses e
JOIN Branches b ON b.BranchID = e.BranchID
GROUP BY b.BranchName, e.Category
ORDER BY b.BranchName, TotalExpense DESC;
GO

-- budget vs actual expenses for the current month
SELECT b.BranchName, b.MonthlyBudget, ISNULL(SUM(e.Amount), 0) AS SpentThisMonth,
       b.MonthlyBudget - ISNULL(SUM(e.Amount), 0) AS Remaining
FROM Branches b
LEFT JOIN Expenses e ON e.BranchID = b.BranchID
                    AND YEAR(e.ExpenseDate) = YEAR(GETDATE())
                    AND MONTH(e.ExpenseDate) = MONTH(GETDATE())
GROUP BY b.BranchName, b.MonthlyBudget;
GO

-- transactions by category: sale, refund and expense in one list
SELECT 'Sale' AS Category, SUM(Amount) AS Total FROM Payments WHERE PaymentType <> 'Refund'
UNION ALL
SELECT 'Refund', SUM(Amount) FROM Payments WHERE PaymentType = 'Refund'
UNION ALL
SELECT 'Expense', SUM(Amount) FROM Expenses WHERE Category <> 'Procurement'
UNION ALL
SELECT 'Procurement', SUM(Amount) FROM Expenses WHERE Category = 'Procurement';
GO


-- 10. Approvals

-- pending requests with the person who asked
SELECT ar.RequestID, ar.RequestType, u.FullName AS RequestedBy, ar.Amount, ar.Reason, ar.RequestDate
FROM Approval_Requests ar
JOIN Users u ON u.UserID = ar.RequestedBy
WHERE ar.RequestStatus = 'Pending'
ORDER BY ar.RequestDate;
GO

-- full approval history
SELECT ah.RequestID, ar.RequestType, u.FullName AS ActionBy, ah.Action, ah.Remarks, ah.ActionDate
FROM Approval_History ah
JOIN Approval_Requests ar ON ar.RequestID = ah.RequestID
JOIN Users u ON u.UserID = ah.ActionBy
ORDER BY ah.RequestID, ah.ActionDate;
GO

-- approval summary by type and status
SELECT RequestType, RequestStatus, COUNT(*) AS TotalRequests
FROM Approval_Requests
GROUP BY RequestType, RequestStatus
ORDER BY RequestType;
GO


-- 11. Users and roles

-- all users with their role and branch
SELECT u.UserID, u.FullName, u.Username, r.RoleName, ISNULL(b.BranchName, 'Head Office') AS Branch, u.IsActive
FROM Users u
JOIN Roles r ON r.RoleID = u.RoleID
LEFT JOIN Branches b ON b.BranchID = u.BranchID
ORDER BY r.RoleID, u.FullName;
GO


-- 12. Sales by branch and by model

-- sales by branch
SELECT b.BranchName, COUNT(*) AS CarsSold, SUM(bk.SalePrice - bk.DiscountAmount) AS SalesValue
FROM Bookings bk
JOIN Vehicles v ON v.VehicleID = bk.VehicleID
JOIN Branches b ON b.BranchID = v.BranchID
WHERE bk.BookingStatus <> 'Cancelled'
GROUP BY b.BranchName
ORDER BY SalesValue DESC;
GO

-- sales by car model
SELECT cm.Make, cm.ModelName, COUNT(*) AS CarsSold
FROM Bookings bk
JOIN Vehicles v ON v.VehicleID = bk.VehicleID
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
WHERE bk.BookingStatus <> 'Cancelled'
GROUP BY cm.Make, cm.ModelName
ORDER BY CarsSold DESC;
GO
