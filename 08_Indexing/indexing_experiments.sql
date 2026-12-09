-- Smart Car Showroom Management System
-- Indexing performance experiments
-- Run order: ddl.sql -> dml.sql -> triggers.sql -> transactions.sql -> views.sql
--            -> large_dataset.sql -> indexing_experiments.sql (this file)
-- The large data set (50,000 cars, 100,000 inquiries, 20,000 payments) is needed, otherwise
-- every table fits in a few pages and indexes make no visible difference.
--
-- In SSMS also turn on "Include Actual Execution Plan" (Ctrl+M) to see the graphical plans.
-- In this script the plans are printed as text with SET SHOWPLAN_TEXT.
-- At the end the final indexes from indexes.sql are in place again.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO

-- hide the "rows affected" messages
SET NOCOUNT ON;
GO


-- Experiment 1: the same queries without and with the indexes

-- step 1: remove the indexes we want to test
DROP INDEX IF EXISTS IX_Vehicles_BranchID_VehicleStatus ON Vehicles;
DROP INDEX IF EXISTS IX_Vehicles_CarModelID_BranchID_VehicleStatus ON Vehicles;
DROP INDEX IF EXISTS IX_Inquiries_ConsultantID_InquiryStatus ON Inquiries;
DROP INDEX IF EXISTS IX_Inquiries_InquiryStatus ON Inquiries;
DROP INDEX IF EXISTS IX_Payments_PaymentDate ON Payments;
GO

-- step 2: execution plans WITHOUT the indexes
SET SHOWPLAN_TEXT ON;
GO
-- Q2 plan
SELECT VehicleID, VIN, Colour, SellingPrice FROM Vehicles
WHERE CarModelID = 5 AND BranchID = 2 AND VehicleStatus = 'Available';
GO
-- Q5 plan
SELECT PaymentID, BookingID, Amount, PaymentDate FROM Payments
WHERE PaymentDate >= DATEADD(DAY, -1, GETDATE());
GO
-- back to normal (run the queries again)
SET SHOWPLAN_TEXT OFF;
GO

-- step 3: run the queries WITHOUT the indexes
PRINT 'Experiment 1: queries without the indexes';
-- show page reads and CPU / elapsed time for each query
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

PRINT 'Q1: car stock of one branch by status';
SELECT VehicleStatus, COUNT(*) AS Cars FROM Vehicles WHERE BranchID = 2 GROUP BY VehicleStatus;
GO
PRINT 'Q2: available cars of one model in one branch';
SELECT VehicleID, VIN, Colour, SellingPrice FROM Vehicles
WHERE CarModelID = 5 AND BranchID = 2 AND VehicleStatus = 'Available';
GO
PRINT 'Q3: number of New leads';
SELECT COUNT(*) AS NewLeads FROM Inquiries WHERE InquiryStatus = 'New';
GO
PRINT 'Q4: active leads of one consultant';
SELECT COUNT(*) AS ActiveLeads FROM Inquiries
WHERE ConsultantID = 3 AND InquiryStatus IN ('New', 'Contacted', 'Test Drive', 'Negotiation', 'Booked');
GO
PRINT 'Q5: payments of the last 1 day';
SELECT PaymentID, BookingID, Amount, PaymentDate FROM Payments
WHERE PaymentDate >= DATEADD(DAY, -1, GETDATE());
GO
PRINT 'Q6: payments of the last 7 days (more rows: the optimizer may prefer a scan)';
SELECT PaymentID, BookingID, Amount, PaymentDate FROM Payments
WHERE PaymentDate >= DATEADD(DAY, -7, GETDATE());
GO

-- switch the statistics off
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

-- step 4: create the indexes again (same definitions as indexes.sql)
CREATE NONCLUSTERED INDEX IX_Vehicles_BranchID_VehicleStatus ON Vehicles (BranchID, VehicleStatus);
CREATE NONCLUSTERED INDEX IX_Vehicles_CarModelID_BranchID_VehicleStatus ON Vehicles (CarModelID, BranchID, VehicleStatus);
CREATE NONCLUSTERED INDEX IX_Inquiries_ConsultantID_InquiryStatus ON Inquiries (ConsultantID, InquiryStatus);
CREATE NONCLUSTERED INDEX IX_Inquiries_InquiryStatus ON Inquiries (InquiryStatus);
CREATE NONCLUSTERED INDEX IX_Payments_PaymentDate ON Payments (PaymentDate);
GO

-- step 5: execution plans WITH the indexes
SET SHOWPLAN_TEXT ON;
GO
-- Q2 plan
SELECT VehicleID, VIN, Colour, SellingPrice FROM Vehicles
WHERE CarModelID = 5 AND BranchID = 2 AND VehicleStatus = 'Available';
GO
-- Q5 plan
SELECT PaymentID, BookingID, Amount, PaymentDate FROM Payments
WHERE PaymentDate >= DATEADD(DAY, -1, GETDATE());
GO
-- back to normal (run the queries again)
SET SHOWPLAN_TEXT OFF;
GO

-- step 6: run the same queries WITH the indexes
PRINT 'Experiment 1: the same queries with the indexes';
-- show page reads and CPU / elapsed time for each query
SET STATISTICS IO ON;
SET STATISTICS TIME ON;
GO

PRINT 'Q1: car stock of one branch by status';
SELECT VehicleStatus, COUNT(*) AS Cars FROM Vehicles WHERE BranchID = 2 GROUP BY VehicleStatus;
GO
PRINT 'Q2: available cars of one model in one branch';
SELECT VehicleID, VIN, Colour, SellingPrice FROM Vehicles
WHERE CarModelID = 5 AND BranchID = 2 AND VehicleStatus = 'Available';
GO
PRINT 'Q3: number of New leads';
SELECT COUNT(*) AS NewLeads FROM Inquiries WHERE InquiryStatus = 'New';
GO
PRINT 'Q4: active leads of one consultant';
SELECT COUNT(*) AS ActiveLeads FROM Inquiries
WHERE ConsultantID = 3 AND InquiryStatus IN ('New', 'Contacted', 'Test Drive', 'Negotiation', 'Booked');
GO
PRINT 'Q5: payments of the last 1 day';
SELECT PaymentID, BookingID, Amount, PaymentDate FROM Payments
WHERE PaymentDate >= DATEADD(DAY, -1, GETDATE());
GO
PRINT 'Q6: payments of the last 7 days (more rows: the optimizer may prefer a scan)';
SELECT PaymentID, BookingID, Amount, PaymentDate FROM Payments
WHERE PaymentDate >= DATEADD(DAY, -7, GETDATE());
GO

-- switch the statistics off
SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO


-- Experiment 3: write overhead of extra indexes
-- (Experiment 2, views vs direct queries, is in 07_Views/view_latency_test.sql)
-- A copy of the Inquiries structure is used, so the real table and its triggers are not touched.
PRINT 'Experiment 3: write overhead of extra indexes';

-- empty copy of the Inquiries table for the test
DROP TABLE IF EXISTS Inquiry_Write_Test;
CREATE TABLE Inquiry_Write_Test (
    InquiryID INT NOT NULL PRIMARY KEY,
    CustomerID INT NOT NULL,
    BranchID INT NOT NULL,
    CarModelID INT NULL,
    ConsultantID INT NULL,
    InquiryType VARCHAR(20) NOT NULL,
    InquirySource VARCHAR(15) NOT NULL,
    Priority VARCHAR(10) NOT NULL,
    InquiryStatus VARCHAR(15) NOT NULL,
    InquiryDate DATETIME NOT NULL
);
GO

-- each run is repeated 3 times and the average time is shown
DECLARE @run INT = 1;
DECLARE @start DATETIME;
DECLARE @insertNoIndex INT = 0, @updateNoIndex INT = 0, @insertWithIndex INT = 0, @updateWithIndex INT = 0;

WHILE @run <= 3
BEGIN
    -- run A: only the clustered primary key
    TRUNCATE TABLE Inquiry_Write_Test;
    DROP INDEX IF EXISTS IX_WT_Status ON Inquiry_Write_Test;
    DROP INDEX IF EXISTS IX_WT_Consultant_Status ON Inquiry_Write_Test;
    DROP INDEX IF EXISTS IX_WT_Branch_Date ON Inquiry_Write_Test;
    DROP INDEX IF EXISTS IX_WT_Customer ON Inquiry_Write_Test;

    -- time the INSERT of all inquiries
    SET @start = GETDATE();
    INSERT INTO Inquiry_Write_Test
    SELECT InquiryID, CustomerID, BranchID, CarModelID, ConsultantID, InquiryType, InquirySource, Priority, InquiryStatus, InquiryDate
    FROM Inquiries;
    SET @insertNoIndex = @insertNoIndex + DATEDIFF(MILLISECOND, @start, GETDATE());

    -- time the UPDATE of the New leads
    SET @start = GETDATE();
    UPDATE Inquiry_Write_Test SET InquiryStatus = 'Contacted' WHERE InquiryStatus = 'New';
    SET @updateNoIndex = @updateNoIndex + DATEDIFF(MILLISECOND, @start, GETDATE());

    -- run B: the same rows again, now with 4 extra nonclustered indexes
    TRUNCATE TABLE Inquiry_Write_Test;
    CREATE NONCLUSTERED INDEX IX_WT_Status ON Inquiry_Write_Test (InquiryStatus);
    CREATE NONCLUSTERED INDEX IX_WT_Consultant_Status ON Inquiry_Write_Test (ConsultantID, InquiryStatus);
    CREATE NONCLUSTERED INDEX IX_WT_Branch_Date ON Inquiry_Write_Test (BranchID, InquiryDate);
    CREATE NONCLUSTERED INDEX IX_WT_Customer ON Inquiry_Write_Test (CustomerID);

    -- time the INSERT again
    SET @start = GETDATE();
    INSERT INTO Inquiry_Write_Test
    SELECT InquiryID, CustomerID, BranchID, CarModelID, ConsultantID, InquiryType, InquirySource, Priority, InquiryStatus, InquiryDate
    FROM Inquiries;
    SET @insertWithIndex = @insertWithIndex + DATEDIFF(MILLISECOND, @start, GETDATE());

    -- time the UPDATE again
    SET @start = GETDATE();
    UPDATE Inquiry_Write_Test SET InquiryStatus = 'Contacted' WHERE InquiryStatus = 'New';
    SET @updateWithIndex = @updateWithIndex + DATEDIFF(MILLISECOND, @start, GETDATE());

    SET @run = @run + 1;
END

-- average times of the 3 runs
SELECT (SELECT COUNT(*) FROM Inquiry_Write_Test) AS RowsInserted,
       @insertNoIndex / 3 AS AvgInsertMs_PrimaryKeyOnly,
       @insertWithIndex / 3 AS AvgInsertMs_With4Indexes,
       @updateNoIndex / 3 AS AvgUpdateMs_PrimaryKeyOnly,
       @updateWithIndex / 3 AS AvgUpdateMs_With4Indexes;

-- index pages that SQL Server had to write and keep up to date
SELECT i.name AS IndexName, SUM(ps.used_page_count) AS PagesUsed
FROM sys.dm_db_partition_stats ps
JOIN sys.indexes i ON i.object_id = ps.object_id AND i.index_id = ps.index_id
WHERE ps.object_id = OBJECT_ID('Inquiry_Write_Test')
GROUP BY i.name;

-- remove the test table
DROP TABLE Inquiry_Write_Test;
GO
