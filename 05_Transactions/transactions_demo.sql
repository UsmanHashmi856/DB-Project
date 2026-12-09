-- Smart Car Showroom Management System
-- Transaction demonstration (run after transactions.sql)
-- Each scenario shows one COMMIT (everything saved) and one ROLLBACK (nothing saved).
-- This script really changes the data. To start again, run ddl.sql, dml.sql, triggers.sql
-- and transactions.sql again.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO

-- hide the "rows affected" messages
SET NOCOUNT ON;

-- the consultant Hamza Tariq (UserID 2) is logged in
EXEC sp_set_session_context @key = N'UserID', @value = 2;
GO


-- Scenario 1 (a): booking a vehicle + reserving stock -> COMMIT
-- Inquiry 26 (Lahore) books car 1 (Toyota Corolla, Lahore) with a 25,000 discount
-- and a 1,000,000 advance.
SELECT 'Before' AS Step, VehicleID, VehicleStatus FROM Vehicles WHERE VehicleID = 1;

-- variable for the new booking ID
DECLARE @bookingID INT;

-- create the booking through the procedure
EXEC sp_CreateBooking @p_InquiryID = 26, @p_VehicleID = 1, @p_DiscountAmount = 25000,
     @p_AdvanceAmount = 1000000, @p_PaymentMethod = 'Cash', @p_UserID = 2,
     @p_BookingID = @bookingID OUTPUT;

-- check the car, the inquiry and the payment
SELECT 'After' AS Step, @bookingID AS NewBookingID;
SELECT 'After' AS Step, VehicleID, VehicleStatus FROM Vehicles WHERE VehicleID = 1;
SELECT 'After' AS Step, InquiryID, InquiryStatus FROM Inquiries WHERE InquiryID = 26;
SELECT 'After' AS Step, p.PaymentID, p.Amount, p.PaymentType, i.InvoiceNumber
FROM Payments p JOIN Invoices i ON i.PaymentID = p.PaymentID WHERE p.BookingID = @bookingID;
GO


-- Scenario 1 (b): booking fails half way -> ROLLBACK
-- Inquiry 27 (Islamabad) books car 13. The booking row is inserted first, but the advance
-- payment uses a payment method that is not allowed ('Cheque'), so the CHECK constraint
-- fails. XACT_ABORT + CATCH roll back the booking too, so car 13 stays Available.
-- car 13 before the booking
SELECT 'Before' AS Step, VehicleID, VehicleStatus FROM Vehicles WHERE VehicleID = 13;

-- try the booking with a wrong payment method
BEGIN TRY
    DECLARE @bookingID INT;
    EXEC sp_CreateBooking @p_InquiryID = 27, @p_VehicleID = 13, @p_AdvanceAmount = 500000,
         @p_PaymentMethod = 'Cheque', @p_BookingID = @bookingID OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- check: car is still Available and no booking was saved
SELECT 'After' AS Step, VehicleID, VehicleStatus FROM Vehicles WHERE VehicleID = 13;
SELECT 'After' AS Step, COUNT(*) AS BookingsForInquiry27 FROM Bookings WHERE InquiryID = 27;
GO


-- Scenario 1 (c): the same car cannot be booked twice -> ROLLBACK
-- try to book car 1 again for another inquiry
BEGIN TRY
    DECLARE @bookingID INT;
    EXEC sp_CreateBooking @p_InquiryID = 28, @p_VehicleID = 1, @p_BookingID = @bookingID OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO


-- Scenario 2 (a): assigning a consultant + updating availability -> COMMIT
-- Inquiry 27 (Islamabad) has no consultant. The least busy consultant is picked
-- automatically; the trigger writes the history row and updates his/her status.
SELECT 'Before' AS Step, sc.ConsultantID, u.FullName, sc.ConsultantStatus
FROM Sales_Consultants sc JOIN Users u ON u.UserID = sc.UserID WHERE u.BranchID = 2;

-- variable for the chosen consultant
DECLARE @consultantID INT;

-- let the procedure pick the least busy consultant
EXEC sp_AssignConsultant @p_InquiryID = 27, @p_UserID = 1, @p_AssignedConsultantID = @consultantID OUTPUT;

-- check the inquiry and the consultant status
SELECT 'After' AS Step, @consultantID AS AssignedConsultant;
SELECT 'After' AS Step, InquiryID, ConsultantID, InquiryStatus FROM Inquiries WHERE InquiryID = 27;
SELECT 'After' AS Step, sc.ConsultantID, u.FullName, sc.ConsultantStatus
FROM Sales_Consultants sc JOIN Users u ON u.UserID = sc.UserID WHERE u.BranchID = 2;
SELECT TOP 1 'History' AS Step, ConsultantID, InquiryID, ActivityType FROM Consultant_Activities ORDER BY ActivityID DESC;
GO


-- Scenario 2 (b): no consultant available -> ROLLBACK
-- Inquiry 29 is in Rawalpindi, where the only consultant (Zain Abbas) is Busy.
BEGIN TRY
    DECLARE @consultantID INT;
    EXEC sp_AssignConsultant @p_InquiryID = 29, @p_AssignedConsultantID = @consultantID OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- check: the inquiry still has no consultant
SELECT 'After' AS Step, InquiryID, ConsultantID, InquiryStatus FROM Inquiries WHERE InquiryID = 29;
GO


-- Scenario 3 (a): recording a payment + generating an invoice -> COMMIT
-- Booking 12 still owes 4,480,000. Paying it fully creates an invoice and the
-- trigger changes the car from Reserved to Sold.
EXEC sp_set_session_context @key = N'UserID', @value = 14;   -- finance officer Saad Akhtar

-- balance and car status before the payment
SELECT 'Before' AS Step, dbo.fn_BookingBalance(12) AS Balance,
       (SELECT VehicleStatus FROM Vehicles WHERE VehicleID = 18) AS VehicleStatus;

-- variable for the new invoice number
DECLARE @invoice VARCHAR(25);

-- pay the remaining amount
EXEC sp_RecordPayment @p_BookingID = 12, @p_Amount = 4480000, @p_PaymentType = 'Remaining',
     @p_PaymentMethod = 'Bank Transfer', @p_BankName = 'HBL', @p_ReferenceNo = 'HBL-778812',
     @p_UserID = 14, @p_InvoiceNumber = @invoice OUTPUT;

-- check: balance is 0, invoice is created and the car is Sold
SELECT 'After' AS Step, @invoice AS InvoiceNumber, dbo.fn_BookingBalance(12) AS Balance,
       (SELECT VehicleStatus FROM Vehicles WHERE VehicleID = 18) AS VehicleStatus;
SELECT TOP 1 'Audit' AS Step, UserID, TableName, RecordID, NewValues FROM Audit_Logs WHERE TableName = 'Payments' ORDER BY AuditID DESC;
GO


-- Scenario 3 (b): payment above the balance -> ROLLBACK
BEGIN TRY
    DECLARE @invoice VARCHAR(25);
    EXEC sp_RecordPayment @p_BookingID = 9, @p_Amount = 5000000, @p_PaymentType = 'Remaining',
         @p_PaymentMethod = 'Cash', @p_InvoiceNumber = @invoice OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO


-- Scenario 3 (c): the same thing written by hand, failing in the second step
-- The payment insert works, but the invoice uses a number that already exists.
-- XACT_STATE() tells us the transaction can not be committed, so we roll back
-- and the payment is removed too.
SET XACT_ABORT ON;

-- payments of booking 9 before
SELECT 'Before' AS Step, COUNT(*) AS PaymentsForBooking9 FROM Payments WHERE BookingID = 9;

-- payment and invoice in one transaction
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO Payments (BookingID, Amount, PaymentType, PaymentMethod)
    VALUES (9, 100000, 'Remaining', 'Cash');

    INSERT INTO Invoices (PaymentID, InvoiceNumber)
    VALUES (SCOPE_IDENTITY(), 'INV-2026-0001');      -- duplicate invoice number

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, XACT_STATE() AS XactStateBeforeRollback, ERROR_MESSAGE() AS ErrorMessage;
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
END CATCH

-- check: the payment was removed as well
SELECT 'After' AS Step, COUNT(*) AS PaymentsForBooking9 FROM Payments WHERE BookingID = 9;

-- switch XACT_ABORT back off
SET XACT_ABORT OFF;
GO


-- SAVE TRANSACTION (savepoint) demo
-- A consultant logs a test drive and some activities. Two wrong activity rows are added by
-- mistake, so we roll back only to the savepoint and keep the test drive.
-- start the transaction
BEGIN TRANSACTION;

-- step 1: schedule the test drive
INSERT INTO Test_Drives (InquiryID, VehicleID, ScheduledAt)
VALUES (26, 3, DATEADD(DAY, 1, GETDATE()));

-- savepoint before the activity rows
SAVE TRANSACTION beforeActivities;

-- two wrong activity rows
INSERT INTO Consultant_Activities (ConsultantID, InquiryID, ActivityType, Notes)
VALUES (1, 26, 'Call', 'wrong row 1'), (1, 26, 'Visit', 'wrong row 2');

-- mistake found: undo only the activity rows
ROLLBACK TRANSACTION beforeActivities;

-- the correct activity row
INSERT INTO Consultant_Activities (ConsultantID, InquiryID, ActivityType, Notes)
VALUES (1, 26, 'Test Drive', 'Test drive scheduled for tomorrow');

-- save the test drive and the correct row
COMMIT TRANSACTION;

-- check: only the correct row and the test drive are saved
SELECT 'After' AS Step, ActivityType, Notes FROM Consultant_Activities WHERE InquiryID = 26 ORDER BY ActivityID;
SELECT 'After' AS Step, TestDriveID, InquiryID, VehicleID, TestDriveStatus FROM Test_Drives WHERE InquiryID = 26;
GO


-- Other business procedures

-- delivery: booking 12 is fully paid now
EXEC sp_DeliverVehicle @p_BookingID = 12;
SELECT 'Delivered' AS Step, b.BookingID, b.BookingStatus, b.DeliveryDate, v.VehicleStatus
FROM Bookings b JOIN Vehicles v ON v.VehicleID = b.VehicleID WHERE b.BookingID = 12;

-- delivery is refused while money is still owed
BEGIN TRY
    EXEC sp_DeliverVehicle @p_BookingID = 9;
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- approvals: admin approves the 120,000 discount on booking 11
EXEC sp_set_session_context @key = N'UserID', @value = 1;
EXEC sp_ProcessApproval @p_RequestID = 8, @p_ApproverID = 1, @p_Decision = 'Approved', @p_Remarks = 'Full payment upfront';
SELECT 'Approved' AS Step, BookingID, DiscountAmount, dbo.fn_BookingBalance(BookingID) AS Balance FROM Bookings WHERE BookingID = 11;

-- finance approves the battery procurement (20 units to stock 35)
SELECT 'Before' AS Step, StockID, Quantity FROM Part_Stock WHERE StockID = 35;
EXEC sp_ProcessApproval @p_RequestID = 6, @p_ApproverID = 14, @p_Decision = 'Approved', @p_Remarks = 'Within budget';
SELECT 'After' AS Step, StockID, Quantity FROM Part_Stock WHERE StockID = 35;
SELECT TOP 1 'Expense' AS Step, BranchID, Category, Amount, Description FROM Expenses ORDER BY ExpenseID DESC;

-- a finance officer cannot approve a vehicle transfer
BEGIN TRY
    EXEC sp_ProcessApproval @p_RequestID = 4, @p_ApproverID = 14, @p_Decision = 'Approved';
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- the admin can, but car 1 was booked in scenario 1, so the transfer is refused
-- and the request stays Pending (the whole approval is rolled back)
BEGIN TRY
    EXEC sp_ProcessApproval @p_RequestID = 4, @p_ApproverID = 1, @p_Decision = 'Approved';
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
SELECT 'After' AS Step, RequestID, RequestStatus FROM Approval_Requests WHERE RequestID = 4;
GO

-- workshop: issue one oil filter to job 10, then complete the job
EXEC sp_set_session_context @key = N'UserID', @value = 10;   -- workshop manager
SELECT 'Before' AS Step, StockID, Quantity FROM Part_Stock WHERE StockID = 1;
EXEC sp_IssueParts @p_ServiceJobID = 10, @p_StockID = 1, @p_Quantity = 1;
SELECT 'After' AS Step, StockID, Quantity FROM Part_Stock WHERE StockID = 1;

-- complete the job with its service charge
EXEC sp_CompleteServiceJob @p_ServiceJobID = 10, @p_ServiceCharge = 15000;
SELECT 'After' AS Step, ServiceJobID, JobStatus, ServiceCharge, CompletedAt FROM Service_Jobs WHERE ServiceJobID = 10;

-- issuing parts from another branch is refused
BEGIN TRY
    EXEC sp_IssueParts @p_ServiceJobID = 8, @p_StockID = 1, @p_Quantity = 1;
END TRY
BEGIN CATCH
    SELECT 'Rolled back' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- clear the logged-in user
EXEC sp_set_session_context @key = N'UserID', @value = NULL;
GO
