-- Smart Car Showroom Management System
-- Triggers
-- Run order: ddl.sql -> dml.sql -> triggers.sql -> transactions.sql -> views.sql -> rbac.sql -> indexes.sql
-- Triggers are created after dml.sql on purpose, so the demo data is not changed twice.
--
-- All triggers are set-based: SQL Server fires a trigger once per statement, so we always
-- join the inserted / deleted tables instead of reading one row into variables.
--
-- The logged-in application user is passed to the triggers through SESSION_CONTEXT:
--     EXEC sp_set_session_context @key = N'UserID', @value = 2;
-- The Streamlit app does this after login. In SSMS it is NULL unless you set it yourself.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO


-- Trigger 01: trg_Bookings_AfterInsert
-- Event: AFTER INSERT on Bookings
-- Rule: a car can only be booked when it is Available (no sale of a reserved or sold car).
-- Effect: the car becomes Reserved and the inquiry becomes Booked.
DROP TRIGGER IF EXISTS trg_Bookings_AfterInsert;
GO

-- create the trigger
CREATE TRIGGER trg_Bookings_AfterInsert
ON Bookings
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- business rule: the vehicle of a new confirmed booking must be Available
    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN Vehicles v ON v.VehicleID = i.VehicleID
               WHERE i.BookingStatus = 'Confirmed' AND v.VehicleStatus <> 'Available')
    BEGIN
        ;THROW 50001, 'Error: this vehicle is already reserved, sold or delivered.', 1;
    END

    -- reserve the vehicles
    UPDATE v
    SET VehicleStatus = 'Reserved'
    FROM Vehicles v
    JOIN inserted i ON i.VehicleID = v.VehicleID
    WHERE i.BookingStatus = 'Confirmed';

    -- move the inquiries to Booked
    UPDATE q
    SET InquiryStatus = 'Booked'
    FROM Inquiries q
    JOIN inserted i ON i.InquiryID = q.InquiryID
    WHERE i.BookingStatus = 'Confirmed';

    -- audit
    INSERT INTO Audit_Logs (UserID, ActionType, TableName, RecordID, OldValues, NewValues)
    SELECT CAST(SESSION_CONTEXT(N'UserID') AS INT), 'INSERT', 'Bookings', i.BookingID, NULL,
           CONCAT('VehicleID=', i.VehicleID, '; SalePrice=', i.SalePrice, '; Discount=', i.DiscountAmount,
                  '; Status=', i.BookingStatus)
    FROM inserted i;
END;
GO


-- Trigger 02: trg_Bookings_AfterUpdate
-- Event: AFTER UPDATE on Bookings
-- Rule: a Completed or Cancelled booking cannot be opened again.
-- Effect: Cancelled -> car goes back to Available and the inquiry is Lost.
--         Completed -> car is Delivered and the inquiry is Delivered.
DROP TRIGGER IF EXISTS trg_Bookings_AfterUpdate;
GO

-- create the trigger
CREATE TRIGGER trg_Bookings_AfterUpdate
ON Bookings
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(BookingStatus) AND NOT UPDATE(DiscountAmount)
        RETURN;

    -- a closed booking cannot be changed back
    IF EXISTS (SELECT 1
               FROM inserted i
               JOIN deleted d ON d.BookingID = i.BookingID
               WHERE d.BookingStatus IN ('Completed', 'Cancelled') AND i.BookingStatus <> d.BookingStatus)
    BEGIN
        ;THROW 50002, 'Error: a completed or cancelled booking cannot be changed.', 1;
    END

    -- cancelled: free the car again
    UPDATE v
    SET VehicleStatus = 'Available'
    FROM Vehicles v
    JOIN inserted i ON i.VehicleID = v.VehicleID
    JOIN deleted d ON d.BookingID = i.BookingID
    WHERE d.BookingStatus = 'Confirmed' AND i.BookingStatus = 'Cancelled';

    UPDATE q
    SET InquiryStatus = 'Lost'
    FROM Inquiries q
    JOIN inserted i ON i.InquiryID = q.InquiryID
    JOIN deleted d ON d.BookingID = i.BookingID
    WHERE d.BookingStatus = 'Confirmed' AND i.BookingStatus = 'Cancelled';

    -- completed: the car is handed over to the customer
    UPDATE v
    SET VehicleStatus = 'Delivered'
    FROM Vehicles v
    JOIN inserted i ON i.VehicleID = v.VehicleID
    JOIN deleted d ON d.BookingID = i.BookingID
    WHERE d.BookingStatus = 'Confirmed' AND i.BookingStatus = 'Completed';

    UPDATE q
    SET InquiryStatus = 'Delivered'
    FROM Inquiries q
    JOIN inserted i ON i.InquiryID = q.InquiryID
    JOIN deleted d ON d.BookingID = i.BookingID
    WHERE d.BookingStatus = 'Confirmed' AND i.BookingStatus = 'Completed';

    -- audit the change
    INSERT INTO Audit_Logs (UserID, ActionType, TableName, RecordID, OldValues, NewValues)
    SELECT CAST(SESSION_CONTEXT(N'UserID') AS INT), 'UPDATE', 'Bookings', i.BookingID,
           CONCAT('Status=', d.BookingStatus, '; Discount=', d.DiscountAmount),
           CONCAT('Status=', i.BookingStatus, '; Discount=', i.DiscountAmount)
    FROM inserted i
    JOIN deleted d ON d.BookingID = i.BookingID
    WHERE i.BookingStatus <> d.BookingStatus OR i.DiscountAmount <> d.DiscountAmount;
END;
GO


-- Trigger 03: trg_Payments_AfterInsert
-- Event: AFTER INSERT on Payments
-- Rule: the customer cannot pay more than the net price of the booking.
-- Effect: every payment is written to Audit_Logs (financial audit), and when a
--         confirmed booking is fully paid its car changes from Reserved to Sold.
DROP TRIGGER IF EXISTS trg_Payments_AfterInsert;
GO

-- create the trigger
CREATE TRIGGER trg_Payments_AfterInsert
ON Payments
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- no over-payment (refunds are not counted as money received)
    IF EXISTS (SELECT 1
               FROM Bookings b
               WHERE b.BookingID IN (SELECT BookingID FROM inserted WHERE PaymentType <> 'Refund')
                 AND (SELECT SUM(p.Amount) FROM Payments p
                      WHERE p.BookingID = b.BookingID AND p.PaymentType <> 'Refund') > b.SalePrice - b.DiscountAmount)
    BEGIN
        ;THROW 50003, 'Error: payment is more than the remaining balance of the booking.', 1;
    END

    -- financial audit log
    INSERT INTO Audit_Logs (UserID, ActionType, TableName, RecordID, OldValues, NewValues)
    SELECT CAST(SESSION_CONTEXT(N'UserID') AS INT), 'INSERT', 'Payments', i.PaymentID, NULL,
           CONCAT('BookingID=', i.BookingID, '; Amount=', i.Amount, '; Type=', i.PaymentType,
                  '; Method=', i.PaymentMethod)
    FROM inserted i;

    -- fully paid confirmed bookings: Reserved -> Sold
    UPDATE v
    SET VehicleStatus = 'Sold'
    FROM Vehicles v
    JOIN Bookings b ON b.VehicleID = v.VehicleID
    WHERE b.BookingID IN (SELECT BookingID FROM inserted)
      AND b.BookingStatus = 'Confirmed'
      AND v.VehicleStatus = 'Reserved'
      AND (SELECT SUM(p.Amount) FROM Payments p
           WHERE p.BookingID = b.BookingID AND p.PaymentType <> 'Refund') = b.SalePrice - b.DiscountAmount;
END;
GO


-- Trigger 04: trg_Payments_BlockChanges
-- Event: INSTEAD OF UPDATE, DELETE on Payments
-- Rule: a recorded payment is never edited or deleted. Mistakes are fixed with a Refund row.
DROP TRIGGER IF EXISTS trg_Payments_BlockChanges;
GO

-- create the trigger
CREATE TRIGGER trg_Payments_BlockChanges
ON Payments
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    ;THROW 50004, 'Error: payments cannot be edited or deleted. Record a refund instead.', 1;
END;
GO


-- Trigger 05: trg_InventoryTransactions_AfterInsert
-- Event: AFTER INSERT on Inventory_Transactions
-- Rule: parts stock can never go below zero.
-- Effect: Procurement and Return add to Part_Stock, Issue and Adjustment (damaged or lost
--         items) take away from it.
DROP TRIGGER IF EXISTS trg_InventoryTransactions_AfterInsert;
GO

-- create the trigger
CREATE TRIGGER trg_InventoryTransactions_AfterInsert
ON Inventory_Transactions
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- net change for every stock row (one statement can hold many transactions)
    DECLARE @changes TABLE (StockID INT PRIMARY KEY, NetChange INT);

    INSERT INTO @changes (StockID, NetChange)
    SELECT StockID,
           SUM(CASE WHEN TransactionType IN ('Procurement', 'Return') THEN Quantity ELSE -Quantity END)
    FROM inserted
    GROUP BY StockID;

    -- business rule: no negative parts stock
    IF EXISTS (SELECT 1
               FROM Part_Stock ps
               JOIN @changes c ON c.StockID = ps.StockID
               WHERE ps.Quantity + c.NetChange < 0)
    BEGIN
        ;THROW 50005, 'Error: not enough parts in stock for this issue.', 1;
    END

    UPDATE ps
    SET Quantity = ps.Quantity + c.NetChange
    FROM Part_Stock ps
    JOIN @changes c ON c.StockID = ps.StockID;
END;
GO


-- Trigger 06: trg_Inquiries_ConsultantChange
-- Event: AFTER INSERT, UPDATE on Inquiries
-- Effect: keeps the consultant assignment history (an 'Assigned' row in Consultant_Activities)
--         and updates consultant availability from the number of active leads:
--         0 leads = Available, 1 to 3 = Assigned, 4 or more = Busy.
DROP TRIGGER IF EXISTS trg_Inquiries_ConsultantChange;
GO

-- create the trigger
CREATE TRIGGER trg_Inquiries_ConsultantChange
ON Inquiries
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT UPDATE(ConsultantID) AND NOT UPDATE(InquiryStatus)
        RETURN;

    -- assignment history: new consultant on a lead
    INSERT INTO Consultant_Activities (ConsultantID, InquiryID, ActivityType, Notes)
    SELECT i.ConsultantID, i.InquiryID, 'Assigned', 'Lead assigned to consultant'
    FROM inserted i
    LEFT JOIN deleted d ON d.InquiryID = i.InquiryID
    WHERE i.ConsultantID IS NOT NULL
      AND (d.InquiryID IS NULL OR d.ConsultantID IS NULL OR d.ConsultantID <> i.ConsultantID);

    -- consultants whose workload may have changed (old and new consultant)
    DECLARE @affected TABLE (ConsultantID INT PRIMARY KEY);

    INSERT INTO @affected (ConsultantID)
    SELECT ConsultantID FROM inserted WHERE ConsultantID IS NOT NULL
    UNION
    SELECT ConsultantID FROM deleted WHERE ConsultantID IS NOT NULL;

    UPDATE sc
    SET ConsultantStatus = CASE
                               WHEN x.ActiveLeads = 0 THEN 'Available'
                               WHEN x.ActiveLeads >= 4 THEN 'Busy'
                               ELSE 'Assigned'
                           END
    FROM Sales_Consultants sc
    JOIN (SELECT a.ConsultantID, COUNT(q.InquiryID) AS ActiveLeads
          FROM @affected a
          LEFT JOIN Inquiries q ON q.ConsultantID = a.ConsultantID
                               AND q.InquiryStatus NOT IN ('Delivered', 'Lost')
          GROUP BY a.ConsultantID) x ON x.ConsultantID = sc.ConsultantID;
END;
GO


-- Trigger 07: trg_Vehicles_AfterUpdate
-- Event: AFTER UPDATE on Vehicles
-- Effect: audits important changes to a car: status (sale / delivery), branch (stock transfer)
--         and prices.
DROP TRIGGER IF EXISTS trg_Vehicles_AfterUpdate;
GO

-- create the trigger
CREATE TRIGGER trg_Vehicles_AfterUpdate
ON Vehicles
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO Audit_Logs (UserID, ActionType, TableName, RecordID, OldValues, NewValues)
    SELECT CAST(SESSION_CONTEXT(N'UserID') AS INT), 'UPDATE', 'Vehicles', i.VehicleID,
           CONCAT('Status=', d.VehicleStatus, '; BranchID=', d.BranchID, '; Cost=', d.PurchaseCost, '; Price=', d.SellingPrice),
           CONCAT('Status=', i.VehicleStatus, '; BranchID=', i.BranchID, '; Cost=', i.PurchaseCost, '; Price=', i.SellingPrice)
    FROM inserted i
    JOIN deleted d ON d.VehicleID = i.VehicleID
    WHERE i.VehicleStatus <> d.VehicleStatus
       OR i.BranchID <> d.BranchID
       OR i.PurchaseCost <> d.PurchaseCost
       OR i.SellingPrice <> d.SellingPrice;
END;
GO


-- Trigger 08: trg_ApprovalRequests_Audit
-- Event: AFTER UPDATE on Approval_Requests
-- Effect: audits every decision on a discount, transfer, refund or procurement request.
DROP TRIGGER IF EXISTS trg_ApprovalRequests_Audit;
GO

-- create the trigger
CREATE TRIGGER trg_ApprovalRequests_Audit
ON Approval_Requests
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO Audit_Logs (UserID, ActionType, TableName, RecordID, OldValues, NewValues)
    SELECT CAST(SESSION_CONTEXT(N'UserID') AS INT), 'UPDATE', 'Approval_Requests', i.RequestID,
           CONCAT('Status=', d.RequestStatus, '; Amount=', d.Amount),
           CONCAT('Status=', i.RequestStatus, '; Amount=', i.Amount)
    FROM inserted i
    JOIN deleted d ON d.RequestID = i.RequestID
    WHERE i.RequestStatus <> d.RequestStatus OR ISNULL(i.Amount, 0) <> ISNULL(d.Amount, 0);
END;
GO


-- Trigger 09: trg_AuditLogs_BlockChanges
-- Event: INSTEAD OF UPDATE, DELETE on Audit_Logs
-- Rule: audit records can only be added, never changed or removed (not even by mistake).
DROP TRIGGER IF EXISTS trg_AuditLogs_BlockChanges;
GO

-- create the trigger
CREATE TRIGGER trg_AuditLogs_BlockChanges
ON Audit_Logs
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    ;THROW 50009, 'Error: audit records cannot be changed or deleted.', 1;
END;
GO


-- list of all triggers
SELECT t.name AS TriggerName, OBJECT_NAME(t.parent_id) AS TableName,
       CASE WHEN t.is_instead_of_trigger = 1 THEN 'INSTEAD OF' ELSE 'AFTER' END AS TriggerType
FROM sys.triggers t
WHERE t.parent_class = 1
ORDER BY TableName, TriggerName;
GO
