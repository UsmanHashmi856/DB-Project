-- Smart Car Showroom Management System
-- Trigger test cases (before / after output for every trigger)
-- Run after triggers.sql. Every test ends with ROLLBACK, so the demo data stays the same
-- and the script can be run again and again.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO

-- hide the "rows affected" messages
SET NOCOUNT ON;

-- pretend the admin (UserID 1) is logged in, so the audit rows have a user
EXEC sp_set_session_context @key = N'UserID', @value = 1;
GO


-- Test 01: trg_Bookings_AfterInsert (booking reserves the car)
-- Expected: vehicle 1 goes from Available to Reserved, inquiry 26 goes to Booked,
--           one audit row is written.
BEGIN TRANSACTION;

-- data before the test
SELECT 'Before' AS Step, VehicleID, VehicleStatus FROM Vehicles WHERE VehicleID = 1;
SELECT 'Before' AS Step, InquiryID, InquiryStatus FROM Inquiries WHERE InquiryID = 26;

-- insert a new booking (the trigger fires here)
INSERT INTO Bookings (InquiryID, VehicleID, SalePrice, DiscountAmount)
VALUES (26, 1, 6900000, 0);

-- check the car, inquiry and audit row
SELECT 'After' AS Step, VehicleID, VehicleStatus FROM Vehicles WHERE VehicleID = 1;
SELECT 'After' AS Step, InquiryID, InquiryStatus FROM Inquiries WHERE InquiryID = 26;
SELECT TOP 1 TableName, ActionType, RecordID, NewValues FROM Audit_Logs WHERE TableName = 'Bookings' ORDER BY AuditID DESC;

-- undo the test
ROLLBACK TRANSACTION;
GO


-- Test 02: trg_Bookings_AfterInsert (business rule)
-- Expected: booking a car that is already Delivered fails with error 50001.
-- (For a Reserved car the unique index UX_Bookings_ActiveVehicle already stops the
--  second booking before the trigger runs, so both layers protect the data.)
BEGIN TRY
    BEGIN TRANSACTION;

    DECLARE @deliveredCar INT = (SELECT TOP 1 VehicleID FROM Vehicles WHERE VehicleStatus = 'Delivered');
    SELECT 'Before' AS Step, VehicleID, VehicleStatus FROM Vehicles WHERE VehicleID = @deliveredCar;

    -- new booking for a car that was already delivered to another customer
    INSERT INTO Bookings (InquiryID, VehicleID, SalePrice)
    VALUES (27, @deliveredCar, 5000000);

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SELECT 'Blocked' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO


-- Test 03: trg_Bookings_AfterUpdate (cancel and complete)
-- Expected: cancelling booking 9 makes its car Available and the inquiry Lost;
--           completing booking 7 makes its car Delivered and the inquiry Delivered.
BEGIN TRANSACTION;

-- data before the test
SELECT 'Before' AS Step, b.BookingID, b.BookingStatus, v.VehicleStatus, q.InquiryStatus
FROM Bookings b JOIN Vehicles v ON v.VehicleID = b.VehicleID JOIN Inquiries q ON q.InquiryID = b.InquiryID
WHERE b.BookingID IN (7, 9);

-- cancel booking 9 and complete booking 7
UPDATE Bookings SET BookingStatus = 'Cancelled' WHERE BookingID = 9;
UPDATE Bookings SET BookingStatus = 'Completed', DeliveryDate = GETDATE() WHERE BookingID = 7;

-- check the bookings, cars and inquiries
SELECT 'After' AS Step, b.BookingID, b.BookingStatus, v.VehicleStatus, q.InquiryStatus
FROM Bookings b JOIN Vehicles v ON v.VehicleID = b.VehicleID JOIN Inquiries q ON q.InquiryID = b.InquiryID
WHERE b.BookingID IN (7, 9);

-- undo the test
ROLLBACK TRANSACTION;
GO


-- Test 04: trg_Bookings_AfterUpdate (business rule)
-- Expected: a completed booking (booking 1) cannot be confirmed again, error 50002.
BEGIN TRY
    BEGIN TRANSACTION;
    UPDATE Bookings SET BookingStatus = 'Confirmed' WHERE BookingID = 1;
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SELECT 'Blocked' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO


-- Test 05: trg_Payments_AfterInsert (audit + Reserved -> Sold)
-- Expected: booking 12 still owes 4,480,000. Paying it makes the car Sold and
--           the payment is written to Audit_Logs.
BEGIN TRANSACTION;

-- data before the test
SELECT 'Before' AS Step, b.BookingID, v.VehicleID, v.VehicleStatus
FROM Bookings b JOIN Vehicles v ON v.VehicleID = b.VehicleID WHERE b.BookingID = 12;

-- pay the remaining amount
INSERT INTO Payments (BookingID, Amount, PaymentType, PaymentMethod)
VALUES (12, 4480000, 'Remaining', 'Bank Transfer');

-- check the car status and the audit row
SELECT 'After' AS Step, b.BookingID, v.VehicleID, v.VehicleStatus
FROM Bookings b JOIN Vehicles v ON v.VehicleID = b.VehicleID WHERE b.BookingID = 12;
SELECT TOP 1 TableName, ActionType, RecordID, UserID, NewValues FROM Audit_Logs WHERE TableName = 'Payments' ORDER BY AuditID DESC;

-- undo the test
ROLLBACK TRANSACTION;
GO


-- Test 06: trg_Payments_AfterInsert (business rule)
-- Expected: paying more than the balance of booking 9 fails with error 50003.
BEGIN TRY
    BEGIN TRANSACTION;
    INSERT INTO Payments (BookingID, Amount, PaymentType, PaymentMethod)
    VALUES (9, 9999999, 'Remaining', 'Cash');
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SELECT 'Blocked' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO


-- Test 07: trg_Payments_BlockChanges
-- Expected: deleting or editing a payment fails with error 50004.
BEGIN TRY
    DELETE FROM Payments WHERE PaymentID = 1;
END TRY
BEGIN CATCH
    SELECT 'Blocked delete' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- try to edit payment 1
BEGIN TRY
    UPDATE Payments SET Amount = 1 WHERE PaymentID = 1;
END TRY
BEGIN CATCH
    SELECT 'Blocked update' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- check: payment 1 is unchanged
SELECT PaymentID, Amount FROM Payments WHERE PaymentID = 1;
GO


-- Test 08: trg_InventoryTransactions_AfterInsert (stock update, many rows in one statement)
-- Expected: stock 1 goes up by 10 - 2 = 8 and stock 2 goes down by 1.
BEGIN TRANSACTION;

-- data before the test
SELECT 'Before' AS Step, StockID, Quantity FROM Part_Stock WHERE StockID IN (1, 2);

-- a Procurement, an Issue and an Adjustment in one INSERT
INSERT INTO Inventory_Transactions (StockID, TransactionType, Quantity, Remarks) VALUES
(1, 'Procurement', 10, 'Trigger test: new stock'),
(1, 'Issue', 2, 'Trigger test: issued'),
(2, 'Adjustment', 1, 'Trigger test: damaged item');

-- check the new quantities
SELECT 'After' AS Step, StockID, Quantity FROM Part_Stock WHERE StockID IN (1, 2);

-- undo the test
ROLLBACK TRANSACTION;
GO


-- Test 09: trg_InventoryTransactions_AfterInsert (business rule)
-- Expected: issuing more parts than we have fails with error 50005, stock is unchanged.
BEGIN TRY
    BEGIN TRANSACTION;
    SELECT 'Before' AS Step, StockID, Quantity FROM Part_Stock WHERE StockID = 1;
    INSERT INTO Inventory_Transactions (StockID, TransactionType, Quantity, Remarks)
    VALUES (1, 'Issue', 500, 'Trigger test: too many');
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SELECT 'Blocked' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- check: stock is unchanged
SELECT 'After' AS Step, StockID, Quantity FROM Part_Stock WHERE StockID = 1;
GO


-- Test 10: trg_Inquiries_ConsultantChange
-- Expected: a new lead for consultant 3 (Bilal, 2 active leads) gets an 'Assigned' history row
--           and he stays Assigned. Moving one more lead to him makes him Busy (4 leads),
--           and Sana (consultant 4) goes down to 1 lead.
BEGIN TRANSACTION;

-- data before the test
SELECT 'Before' AS Step, ConsultantID, ConsultantStatus FROM Sales_Consultants WHERE ConsultantID IN (3, 4);

-- new lead for consultant 3
INSERT INTO Inquiries (CustomerID, BranchID, CarModelID, ConsultantID, InquiryType, Priority)
VALUES (5, 2, 3, 3, 'Purchase', 'Hot');

-- the history row written by the trigger
SELECT TOP 1 'History' AS Step, ConsultantID, InquiryID, ActivityType, Notes
FROM Consultant_Activities ORDER BY ActivityID DESC;

-- move lead 17 from consultant 4 to consultant 3
UPDATE Inquiries SET ConsultantID = 3 WHERE InquiryID = 17;

-- check the status of both consultants
SELECT 'After' AS Step, ConsultantID, ConsultantStatus FROM Sales_Consultants WHERE ConsultantID IN (3, 4);

-- undo the test
ROLLBACK TRANSACTION;
GO


-- Test 11: trg_Vehicles_AfterUpdate (transfer audit)
-- Expected: moving vehicle 3 to Karachi (branch 3) writes old and new branch to Audit_Logs.
BEGIN TRANSACTION;

-- move car 3 to Karachi
UPDATE Vehicles SET BranchID = 3 WHERE VehicleID = 3;

-- the audit row written by the trigger
SELECT TOP 1 TableName, ActionType, RecordID, OldValues, NewValues
FROM Audit_Logs WHERE TableName = 'Vehicles' ORDER BY AuditID DESC;

-- undo the test
ROLLBACK TRANSACTION;
GO


-- Test 12: trg_ApprovalRequests_Audit
-- Expected: rejecting request 8 writes Pending -> Rejected to Audit_Logs.
BEGIN TRANSACTION;

-- reject request 8
UPDATE Approval_Requests SET RequestStatus = 'Rejected' WHERE RequestID = 8;

-- the audit row written by the trigger
SELECT TOP 1 TableName, ActionType, RecordID, OldValues, NewValues
FROM Audit_Logs WHERE TableName = 'Approval_Requests' ORDER BY AuditID DESC;

-- undo the test
ROLLBACK TRANSACTION;
GO


-- Test 13: trg_AuditLogs_BlockChanges
-- Expected: deleting or editing audit rows fails with error 50009.
BEGIN TRY
    DELETE FROM Audit_Logs;
END TRY
BEGIN CATCH
    SELECT 'Blocked delete' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- try to edit the audit rows
BEGIN TRY
    UPDATE Audit_Logs SET NewValues = 'changed';
END TRY
BEGIN CATCH
    SELECT 'Blocked update' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- clear the test user
EXEC sp_set_session_context @key = N'UserID', @value = NULL;
GO
