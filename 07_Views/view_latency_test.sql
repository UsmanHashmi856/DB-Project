-- Smart Car Showroom Management System
-- Experiment 2: views vs direct (base-table) queries
-- Run on the large data set: ddl -> dml -> triggers -> transactions -> views -> large_dataset
-- -> indexes -> this file.
-- Each report is written twice: once on the base tables and once through the view.
-- We compare logical reads, CPU / elapsed time and the execution plans.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO

-- hide the "rows affected" messages
SET NOCOUNT ON;
GO


-- Part 1: execution plans (if the text is the same, SQL Server runs the same work)
-- show the plan as text instead of running the query
SET SHOWPLAN_TEXT ON;
GO
-- R1 direct
SELECT b.BranchName, COUNT(*) AS AvailableCars, AVG(v.SellingPrice) AS AvgPrice
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
JOIN Branches b ON b.BranchID = v.BranchID
WHERE v.VehicleStatus = 'Available'
GROUP BY b.BranchName;
GO
-- R1 through the view
SELECT BranchName, COUNT(*) AS AvailableCars, AVG(SellingPrice) AS AvgPrice
FROM Available_Vehicles_View
GROUP BY BranchName;
GO
-- back to normal (run the queries again)
SET SHOWPLAN_TEXT OFF;
GO


-- Part 2: STATISTICS IO / TIME for three reports
-- show page reads and CPU / elapsed time for each query
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

-- R1 on the base tables
PRINT 'R1 direct query: available cars per branch';
SELECT b.BranchName, COUNT(*) AS AvailableCars, AVG(v.SellingPrice) AS AvgPrice
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
JOIN Branches b ON b.BranchID = v.BranchID
WHERE v.VehicleStatus = 'Available'
GROUP BY b.BranchName;
GO
-- R1 through Available_Vehicles_View
PRINT 'R1 through the view: available cars per branch';
SELECT BranchName, COUNT(*) AS AvailableCars, AVG(SellingPrice) AS AvgPrice
FROM Available_Vehicles_View
GROUP BY BranchName;
GO

-- R2 on the base tables
PRINT 'R2 direct query: sales by branch and make';
SELECT b.BranchName, cm.Make, COUNT(*) AS CarsSold, SUM(bk.SalePrice - bk.DiscountAmount) AS SalesValue
FROM Bookings bk
JOIN Vehicles v ON v.VehicleID = bk.VehicleID
JOIN Branches b ON b.BranchID = v.BranchID
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
JOIN Inquiries i ON i.InquiryID = bk.InquiryID
WHERE bk.BookingStatus <> 'Cancelled'
GROUP BY b.BranchName, cm.Make;
GO
-- R2 through Sales_Report_View
PRINT 'R2 through the view: sales by branch and make';
SELECT BranchName, Make, COUNT(*) AS CarsSold, SUM(NetPrice) AS SalesValue
FROM Sales_Report_View
WHERE BookingStatus <> 'Cancelled'
GROUP BY BranchName, Make;
GO

-- R3 on the base tables
PRINT 'R3 direct query: latest 20 open leads of consultant 3';
SELECT TOP 20 i.InquiryID, c.FullName, c.Phone, i.InquiryStatus, i.InquiryDate
FROM Inquiries i
JOIN Customers c ON c.CustomerID = i.CustomerID
WHERE i.ConsultantID = 3 AND i.InquiryStatus IN ('New', 'Contacted')
ORDER BY i.InquiryDate DESC;
GO
-- R3 through Consultant_Lead_View
PRINT 'R3 through the view: latest 20 open leads of consultant 3';
SELECT TOP 20 InquiryID, CustomerName, CustomerPhone, InquiryStatus, InquiryDate
FROM Consultant_Lead_View
WHERE ConsultantID = 3 AND InquiryStatus IN ('New', 'Contacted')
ORDER BY InquiryDate DESC;
GO

-- switch the statistics off
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO


-- Part 3: average time over 20 runs of each report
-- (one run takes only a few milliseconds, so we repeat it to get a stable number)
-- loop counter, start time, a dummy result and the total time of each report
DECLARE @i INT;
DECLARE @start DATETIME;
DECLARE @x INT;
DECLARE @r1Direct INT, @r1View INT, @r2Direct INT, @r2View INT, @r3Direct INT, @r3View INT;

-- R1 direct, 20 times
SET @i = 1; SET @start = GETDATE();
WHILE @i <= 20
BEGIN
    SELECT @x = SUM(c) FROM (SELECT b.BranchName, COUNT(*) AS c FROM Vehicles v
        JOIN Car_Models cm ON cm.CarModelID = v.CarModelID JOIN Branches b ON b.BranchID = v.BranchID
        WHERE v.VehicleStatus = 'Available' GROUP BY b.BranchName) t;
    SET @i = @i + 1;
END
SET @r1Direct = DATEDIFF(MILLISECOND, @start, GETDATE());

-- R1 view, 20 times
SET @i = 1; SET @start = GETDATE();
WHILE @i <= 20
BEGIN
    SELECT @x = SUM(c) FROM (SELECT BranchName, COUNT(*) AS c FROM Available_Vehicles_View GROUP BY BranchName) t;
    SET @i = @i + 1;
END
SET @r1View = DATEDIFF(MILLISECOND, @start, GETDATE());

-- R2 direct, 20 times
SET @i = 1; SET @start = GETDATE();
WHILE @i <= 20
BEGIN
    SELECT @x = COUNT(*) FROM (SELECT b.BranchName, cm.Make, SUM(bk.SalePrice - bk.DiscountAmount) AS s
        FROM Bookings bk JOIN Vehicles v ON v.VehicleID = bk.VehicleID JOIN Branches b ON b.BranchID = v.BranchID
        JOIN Car_Models cm ON cm.CarModelID = v.CarModelID JOIN Inquiries i ON i.InquiryID = bk.InquiryID
        WHERE bk.BookingStatus <> 'Cancelled' GROUP BY b.BranchName, cm.Make) t;
    SET @i = @i + 1;
END
SET @r2Direct = DATEDIFF(MILLISECOND, @start, GETDATE());

-- R2 view, 20 times
SET @i = 1; SET @start = GETDATE();
WHILE @i <= 20
BEGIN
    SELECT @x = COUNT(*) FROM (SELECT BranchName, Make, SUM(NetPrice) AS s FROM Sales_Report_View
        WHERE BookingStatus <> 'Cancelled' GROUP BY BranchName, Make) t;
    SET @i = @i + 1;
END
SET @r2View = DATEDIFF(MILLISECOND, @start, GETDATE());

-- R3 direct, 20 times
SET @i = 1; SET @start = GETDATE();
WHILE @i <= 20
BEGIN
    SELECT @x = SUM(t.InquiryID) FROM (SELECT TOP 20 i.InquiryID FROM Inquiries i JOIN Customers c ON c.CustomerID = i.CustomerID
        WHERE i.ConsultantID = 3 AND i.InquiryStatus IN ('New', 'Contacted') ORDER BY i.InquiryDate DESC) t;
    SET @i = @i + 1;
END
SET @r3Direct = DATEDIFF(MILLISECOND, @start, GETDATE());

-- R3 view, 20 times
SET @i = 1; SET @start = GETDATE();
WHILE @i <= 20
BEGIN
    SELECT @x = SUM(t.InquiryID) FROM (SELECT TOP 20 InquiryID FROM Consultant_Lead_View
        WHERE ConsultantID = 3 AND InquiryStatus IN ('New', 'Contacted') ORDER BY InquiryDate DESC) t;
    SET @i = @i + 1;
END
SET @r3View = DATEDIFF(MILLISECOND, @start, GETDATE());

-- average milliseconds per run
SELECT 'R1 available cars per branch' AS Report, @r1Direct / 20.0 AS AvgMs_Direct, @r1View / 20.0 AS AvgMs_View
UNION ALL
SELECT 'R2 sales by branch and make', @r2Direct / 20.0, @r2View / 20.0
UNION ALL
SELECT 'R3 latest 20 open leads of consultant 3', @r3Direct / 20.0, @r3View / 20.0;
GO
