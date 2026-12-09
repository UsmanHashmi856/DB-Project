-- Smart Car Showroom Management System
-- Indexing strategy
-- Run after views.sql. The performance experiments are in indexing_experiments.sql.
--
-- Already created by ddl.sql (not repeated here):
--   * a CLUSTERED index on every primary key (e.g. PK_Vehicles on VehicleID). The table rows
--     are stored in this order, so finding a row by its ID is always fast.
--   * a NONCLUSTERED unique index for every UNIQUE constraint, e.g. UQ_Vehicles_VIN (chassis
--     number search), UQ_Customers_CNIC, UQ_Customers_Phone (customer search by phone),
--     UQ_CarModels_MakeModelVariant (make / model search). So we do not add another index on
--     the phone number or on make / model.
--   * UX_Bookings_ActiveVehicle, the filtered unique index that stops double booking.
--
-- The indexes below are added only for searches the app really runs. We did not index every
-- column, because every extra index makes INSERT and UPDATE slower (see experiment 3).

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO


-- Composite indexes

-- 01: stock of a branch by status ("available cars in Lahore", branch inventory counts)
DROP INDEX IF EXISTS IX_Vehicles_BranchID_VehicleStatus ON Vehicles;
CREATE NONCLUSTERED INDEX IX_Vehicles_BranchID_VehicleStatus
ON Vehicles (BranchID, VehicleStatus);
GO

-- 02: a model in a branch with a status ("available Corollas in Islamabad")
DROP INDEX IF EXISTS IX_Vehicles_CarModelID_BranchID_VehicleStatus ON Vehicles;
CREATE NONCLUSTERED INDEX IX_Vehicles_CarModelID_BranchID_VehicleStatus
ON Vehicles (CarModelID, BranchID, VehicleStatus);
GO

-- 03: active leads of a consultant (lead list, and the consultant availability trigger)
DROP INDEX IF EXISTS IX_Inquiries_ConsultantID_InquiryStatus ON Inquiries;
CREATE NONCLUSTERED INDEX IX_Inquiries_ConsultantID_InquiryStatus
ON Inquiries (ConsultantID, InquiryStatus);
GO


-- Single-column indexes

-- 04: lead pipeline by status ("all New leads")
DROP INDEX IF EXISTS IX_Inquiries_InquiryStatus ON Inquiries;
CREATE NONCLUSTERED INDEX IX_Inquiries_InquiryStatus
ON Inquiries (InquiryStatus);
GO

-- 05: payments in a date range (daily / monthly finance reports) - transaction timestamp
DROP INDEX IF EXISTS IX_Payments_PaymentDate ON Payments;
CREATE NONCLUSTERED INDEX IX_Payments_PaymentDate
ON Payments (PaymentDate);
GO

-- 06: all payments of one booking (balance check in every payment and in the trigger)
DROP INDEX IF EXISTS IX_Payments_BookingID ON Payments;
CREATE NONCLUSTERED INDEX IX_Payments_BookingID
ON Payments (BookingID);
GO

-- 07: parts movements in a date range - transaction timestamp
DROP INDEX IF EXISTS IX_InventoryTransactions_TransactionDate ON Inventory_Transactions;
CREATE NONCLUSTERED INDEX IX_InventoryTransactions_TransactionDate
ON Inventory_Transactions (TransactionDate);
GO


-- list of all indexes in the database
SELECT t.name AS TableName, i.name AS IndexName, i.type_desc AS IndexType,
       i.is_unique AS IsUnique,
       STUFF((SELECT ', ' + c.name
              FROM sys.index_columns ic
              JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
              WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id
              ORDER BY ic.key_ordinal
              FOR XML PATH('')), 1, 2, '') AS IndexColumns
FROM sys.indexes i
JOIN sys.tables t ON t.object_id = i.object_id
WHERE i.type > 0
ORDER BY t.name, i.type, i.name;
GO
