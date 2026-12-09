-- Smart Car Showroom Management System
-- Stored procedures and transactions
-- Run after triggers.sql (the procedures rely on the triggers for status changes).
--
-- Every procedure follows the same pattern:
--   SET XACT_ABORT ON         -> any run-time error dooms the transaction, so nothing is half saved
--   BEGIN TRY
--       BEGIN TRANSACTION
--       validate + lock the rows we depend on (UPDLOCK, HOLDLOCK, ROWLOCK)
--       do all the related inserts / updates
--       COMMIT TRANSACTION
--   END TRY
--   BEGIN CATCH
--       IF XACT_STATE() <> 0 ROLLBACK TRANSACTION   -> undo everything
--       THROW                                       -> send the error to the caller (Streamlit)
--   END CATCH
--
-- Isolation level: READ COMMITTED (the SQL Server default). Instead of making the whole
-- transaction SERIALIZABLE, only the critical row is locked with UPDLOCK + HOLDLOCK, so two
-- people cannot book the same car at the same time, while other users are not blocked.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO


-- Procedure 01: sp_CreateBooking
-- Scenario 1: booking a vehicle + reserving stock (+ advance payment and invoice)
CREATE OR ALTER PROCEDURE sp_CreateBooking
    @p_InquiryID INT,
    @p_VehicleID INT,
    @p_DiscountAmount DECIMAL(12,2) = 0,
    @p_AdvanceAmount DECIMAL(12,2) = 0,
    @p_PaymentMethod VARCHAR(20) = 'Cash',
    @p_UserID INT = NULL,
    @p_BookingID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

    DECLARE @vehicleStatus VARCHAR(12);
    DECLARE @vehicleBranch INT;
    DECLARE @price DECIMAL(12,2);
    DECLARE @inquiryBranch INT;
    DECLARE @consultantID INT;
    DECLARE @discountLimit DECIMAL(12,2);
    DECLARE @paymentID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- step 1: lock the car row. A second session asking for the same car waits here
        -- until we commit or roll back, and then sees the new status.
        SELECT @vehicleStatus = VehicleStatus, @vehicleBranch = BranchID, @price = SellingPrice
        FROM Vehicles WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        WHERE VehicleID = @p_VehicleID;

        IF @vehicleStatus IS NULL
            THROW 50101, 'Error: vehicle not found.', 1;

        IF @vehicleStatus <> 'Available'
            THROW 50102, 'Error: this vehicle is not available any more (already reserved or sold).', 1;

        -- step 2: check the inquiry
        SELECT @inquiryBranch = BranchID, @consultantID = ConsultantID
        FROM Inquiries WITH (UPDLOCK)
        WHERE InquiryID = @p_InquiryID;

        IF @inquiryBranch IS NULL
            THROW 50103, 'Error: inquiry not found.', 1;

        IF EXISTS (SELECT 1 FROM Bookings WHERE InquiryID = @p_InquiryID)
            THROW 50104, 'Error: this inquiry already has a booking.', 1;

        IF @inquiryBranch <> @vehicleBranch
            THROW 50105, 'Error: the car is in another branch. Request a vehicle transfer first.', 1;

        -- step 3: a discount above the consultant limit needs an approval request instead
        SELECT @discountLimit = DiscountLimit FROM Sales_Consultants WHERE ConsultantID = @consultantID;

        IF @p_DiscountAmount > ISNULL(@discountLimit, 0)
            THROW 50106, 'Error: discount is above the consultant limit. Submit a discount approval request.', 1;

        IF @p_AdvanceAmount < 0 OR @p_AdvanceAmount > @price - @p_DiscountAmount
            THROW 50107, 'Error: advance amount is not valid.', 1;

        -- step 4: create the booking (trigger trg_Bookings_AfterInsert reserves the car
        -- and moves the inquiry to Booked)
        INSERT INTO Bookings (InquiryID, VehicleID, SalePrice, DiscountAmount)
        VALUES (@p_InquiryID, @p_VehicleID, @price, @p_DiscountAmount);

        SET @p_BookingID = SCOPE_IDENTITY();

        -- step 5: advance payment + invoice (optional)
        IF @p_AdvanceAmount > 0
        BEGIN
            INSERT INTO Payments (BookingID, Amount, PaymentType, PaymentMethod)
            VALUES (@p_BookingID, @p_AdvanceAmount,
                    CASE WHEN @p_AdvanceAmount = @price - @p_DiscountAmount THEN 'Full' ELSE 'Advance' END,
                    @p_PaymentMethod);

            SET @paymentID = SCOPE_IDENTITY();

            INSERT INTO Invoices (PaymentID, InvoiceNumber)
            VALUES (@paymentID, 'INV-' + CAST(YEAR(GETDATE()) AS VARCHAR(4)) + '-' + RIGHT('0000' + CAST(@paymentID AS VARCHAR(10)), 4));
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


-- Procedure 02: sp_RecordPayment
-- Scenario 3: recording a payment + generating an invoice
CREATE OR ALTER PROCEDURE sp_RecordPayment
    @p_BookingID INT,
    @p_Amount DECIMAL(12,2),
    @p_PaymentType VARCHAR(12),
    @p_PaymentMethod VARCHAR(20),
    @p_BankName VARCHAR(60) = NULL,
    @p_ReferenceNo VARCHAR(40) = NULL,
    @p_UserID INT = NULL,
    @p_InvoiceNumber VARCHAR(25) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @status VARCHAR(12);
    DECLARE @netPrice DECIMAL(12,2);
    DECLARE @paid DECIMAL(12,2);
    DECLARE @paymentID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- lock the booking so two payments for the same booking are handled one by one
        SELECT @status = BookingStatus, @netPrice = SalePrice - DiscountAmount
        FROM Bookings WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        WHERE BookingID = @p_BookingID;

        IF @status IS NULL
            THROW 50201, 'Error: booking not found.', 1;

        IF @status <> 'Confirmed'
            THROW 50202, 'Error: payments can only be taken for a confirmed booking.', 1;

        IF @p_PaymentType = 'Refund'
            THROW 50203, 'Error: refunds are made through an approved refund request.', 1;

        SELECT @paid = ISNULL(SUM(Amount), 0)
        FROM Payments
        WHERE BookingID = @p_BookingID AND PaymentType <> 'Refund';

        IF @p_Amount <= 0 OR @p_Amount > @netPrice - @paid
            THROW 50204, 'Error: amount must be more than zero and not more than the remaining balance.', 1;

        IF @p_PaymentMethod IN ('Bank Transfer', 'Bank Leasing') AND @p_BankName IS NULL
            THROW 50205, 'Error: bank name is required for bank payments.', 1;

        -- payment (trigger writes the audit row and marks the car Sold when fully paid)
        INSERT INTO Payments (BookingID, Amount, PaymentType, PaymentMethod, BankName, ReferenceNo)
        VALUES (@p_BookingID, @p_Amount, @p_PaymentType, @p_PaymentMethod, @p_BankName, @p_ReferenceNo);

        SET @paymentID = SCOPE_IDENTITY();

        -- invoice for the payment, number is based on the payment id so it is always unique
        SET @p_InvoiceNumber = 'INV-' + CAST(YEAR(GETDATE()) AS VARCHAR(4)) + '-' + RIGHT('0000' + CAST(@paymentID AS VARCHAR(10)), 4);

        INSERT INTO Invoices (PaymentID, InvoiceNumber)
        VALUES (@paymentID, @p_InvoiceNumber);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


-- Procedure 03: sp_AssignConsultant
-- Scenario 2: assigning a consultant + updating availability
-- If @p_ConsultantID is NULL, the least busy consultant of the branch is picked.
CREATE OR ALTER PROCEDURE sp_AssignConsultant
    @p_InquiryID INT,
    @p_ConsultantID INT = NULL,
    @p_UserID INT = NULL,
    @p_AssignedConsultantID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @branchID INT;
    DECLARE @inquiryStatus VARCHAR(15);
    DECLARE @consultantBranch INT;
    DECLARE @consultantStatus VARCHAR(15);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @branchID = BranchID, @inquiryStatus = InquiryStatus
        FROM Inquiries WITH (UPDLOCK, ROWLOCK)
        WHERE InquiryID = @p_InquiryID;

        IF @branchID IS NULL
            THROW 50301, 'Error: inquiry not found.', 1;

        IF @inquiryStatus IN ('Delivered', 'Lost')
            THROW 50302, 'Error: this inquiry is already closed.', 1;

        IF @p_ConsultantID IS NULL
        BEGIN
            -- pick the consultant of this branch with the fewest active leads (not Busy)
            SELECT TOP 1 @p_ConsultantID = sc.ConsultantID
            FROM Sales_Consultants sc WITH (UPDLOCK)
            JOIN Users u ON u.UserID = sc.UserID
            WHERE u.BranchID = @branchID AND u.IsActive = 1 AND sc.ConsultantStatus <> 'Busy'
            ORDER BY (SELECT COUNT(*) FROM Inquiries q
                      WHERE q.ConsultantID = sc.ConsultantID AND q.InquiryStatus NOT IN ('Delivered', 'Lost')),
                     sc.ConsultantID;

            IF @p_ConsultantID IS NULL
                THROW 50303, 'Error: no consultant is available in this branch right now.', 1;
        END
        ELSE
        BEGIN
            SELECT @consultantBranch = u.BranchID, @consultantStatus = sc.ConsultantStatus
            FROM Sales_Consultants sc WITH (UPDLOCK)
            JOIN Users u ON u.UserID = sc.UserID
            WHERE sc.ConsultantID = @p_ConsultantID;

            IF @consultantBranch IS NULL
                THROW 50304, 'Error: consultant not found.', 1;

            IF @consultantBranch <> @branchID
                THROW 50305, 'Error: the consultant works in another branch.', 1;

            IF @consultantStatus = 'Busy'
                THROW 50306, 'Error: this consultant is busy. Choose another consultant.', 1;
        END

        -- assign (trigger trg_Inquiries_ConsultantChange writes the history row
        -- and updates the availability of the old and new consultant)
        UPDATE Inquiries
        SET ConsultantID = @p_ConsultantID,
            InquiryStatus = CASE WHEN InquiryStatus = 'New' THEN 'Contacted' ELSE InquiryStatus END
        WHERE InquiryID = @p_InquiryID;

        SET @p_AssignedConsultantID = @p_ConsultantID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


-- Procedure 04: sp_ProcessApproval
-- Approves or rejects a request and applies the result in the same transaction.
-- Admin approves discounts and transfers, Finance approves refunds and procurement.
CREATE OR ALTER PROCEDURE sp_ProcessApproval
    @p_RequestID INT,
    @p_ApproverID INT,
    @p_Decision VARCHAR(10),
    @p_Remarks VARCHAR(300) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @type VARCHAR(20);
    DECLARE @status VARCHAR(10);
    DECLARE @requestedBy INT;
    DECLARE @bookingID INT;
    DECLARE @vehicleID INT;
    DECLARE @toBranch INT;
    DECLARE @stockID INT;
    DECLARE @quantity INT;
    DECLARE @amount DECIMAL(12,2);
    DECLARE @approverRole VARCHAR(30);
    DECLARE @branchID INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @type = RequestType, @status = RequestStatus, @requestedBy = RequestedBy,
               @bookingID = BookingID, @vehicleID = VehicleID, @toBranch = ToBranchID,
               @stockID = StockID, @quantity = Quantity, @amount = Amount
        FROM Approval_Requests WITH (UPDLOCK, HOLDLOCK)
        WHERE RequestID = @p_RequestID;

        IF @type IS NULL
            THROW 50401, 'Error: request not found.', 1;

        IF @status <> 'Pending'
            THROW 50402, 'Error: this request has already been decided.', 1;

        IF @p_Decision NOT IN ('Approved', 'Rejected')
            THROW 50403, 'Error: decision must be Approved or Rejected.', 1;

        IF @p_ApproverID = @requestedBy
            THROW 50404, 'Error: you cannot approve your own request.', 1;

        SELECT @approverRole = r.RoleName
        FROM Users u JOIN Roles r ON r.RoleID = u.RoleID
        WHERE u.UserID = @p_ApproverID AND u.IsActive = 1;

        IF NOT (@approverRole = 'Administrator'
                OR (@approverRole = 'Finance Officer' AND @type IN ('Refund', 'Procurement')))
            THROW 50405, 'Error: you are not allowed to approve this type of request.', 1;

        -- save the decision and the history row
        UPDATE Approval_Requests SET RequestStatus = @p_Decision WHERE RequestID = @p_RequestID;

        INSERT INTO Approval_History (RequestID, ActionBy, Action, Remarks)
        VALUES (@p_RequestID, @p_ApproverID, @p_Decision, @p_Remarks);

        -- apply the approved request
        IF @p_Decision = 'Approved'
        BEGIN
            IF @type = 'Discount'
            BEGIN
                IF (SELECT BookingStatus FROM Bookings WHERE BookingID = @bookingID) <> 'Confirmed'
                    THROW 50406, 'Error: discount can only be given on a confirmed booking.', 1;

                UPDATE Bookings SET DiscountAmount = @amount WHERE BookingID = @bookingID;
            END

            IF @type = 'Vehicle Transfer'
            BEGIN
                IF (SELECT VehicleStatus FROM Vehicles WITH (UPDLOCK) WHERE VehicleID = @vehicleID) <> 'Available'
                    THROW 50407, 'Error: only an available car can be transferred.', 1;

                UPDATE Vehicles SET BranchID = @toBranch WHERE VehicleID = @vehicleID;
            END

            IF @type = 'Refund'
            BEGIN
                INSERT INTO Payments (BookingID, Amount, PaymentType, PaymentMethod)
                VALUES (@bookingID, @amount, 'Refund', 'Bank Transfer');

                -- the booking is cancelled, the trigger makes the car Available again
                UPDATE Bookings SET BookingStatus = 'Cancelled' WHERE BookingID = @bookingID AND BookingStatus = 'Confirmed';
            END

            IF @type = 'Procurement'
            BEGIN
                IF @stockID IS NOT NULL
                BEGIN
                    -- new parts arrive: the trigger adds them to Part_Stock
                    INSERT INTO Inventory_Transactions (StockID, TransactionType, Quantity, Remarks)
                    VALUES (@stockID, 'Procurement', @quantity, CONCAT('Approved request #', @p_RequestID));

                    SELECT @branchID = ps.BranchID,
                           @amount = ISNULL(@amount, p.UnitPrice * @quantity)
                    FROM Part_Stock ps JOIN Parts p ON p.PartID = ps.PartID
                    WHERE ps.StockID = @stockID;
                END
                ELSE
                    SELECT @branchID = ISNULL(BranchID, 1) FROM Users WHERE UserID = @requestedBy;

                INSERT INTO Expenses (BranchID, Category, Amount, Description)
                VALUES (@branchID, 'Procurement', @amount, CONCAT('Approved procurement request #', @p_RequestID));
            END
        END

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


-- Procedure 05: sp_SubmitApproval
-- Creates a request and its 'Submitted' history row in one transaction.
CREATE OR ALTER PROCEDURE sp_SubmitApproval
    @p_RequestType VARCHAR(20),
    @p_RequestedBy INT,
    @p_BookingID INT = NULL,
    @p_VehicleID INT = NULL,
    @p_ToBranchID INT = NULL,
    @p_StockID INT = NULL,
    @p_Quantity INT = NULL,
    @p_Amount DECIMAL(12,2) = NULL,
    @p_Reason VARCHAR(300) = NULL,
    @p_RequestID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @bookingStatus VARCHAR(12);
    DECLARE @netPrice DECIMAL(12,2);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM Users WHERE UserID = @p_RequestedBy AND IsActive = 1)
            THROW 50411, 'Error: user not found.', 1;

        IF @p_RequestType IN ('Discount', 'Refund')
        BEGIN
            SELECT @bookingStatus = BookingStatus, @netPrice = SalePrice - DiscountAmount
            FROM Bookings WHERE BookingID = @p_BookingID;

            IF @bookingStatus IS NULL OR @bookingStatus <> 'Confirmed'
                THROW 50412, 'Error: choose a confirmed booking.', 1;

            IF @p_RequestType = 'Discount' AND (@p_Amount IS NULL OR @p_Amount <= 0 OR @p_Amount >= @netPrice)
                THROW 50413, 'Error: discount amount is not valid.', 1;

            IF @p_RequestType = 'Refund' AND (@p_Amount IS NULL OR @p_Amount <= 0
                OR @p_Amount > (SELECT ISNULL(SUM(Amount), 0) FROM Payments WHERE BookingID = @p_BookingID AND PaymentType <> 'Refund'))
                THROW 50414, 'Error: refund cannot be more than the amount paid.', 1;
        END

        IF @p_RequestType = 'Vehicle Transfer'
        BEGIN
            IF NOT EXISTS (SELECT 1 FROM Vehicles WHERE VehicleID = @p_VehicleID AND VehicleStatus = 'Available')
                THROW 50415, 'Error: only an available car can be transferred.', 1;

            IF EXISTS (SELECT 1 FROM Vehicles WHERE VehicleID = @p_VehicleID AND BranchID = @p_ToBranchID)
                THROW 50416, 'Error: the car is already in that branch.', 1;
        END

        IF EXISTS (SELECT 1 FROM Approval_Requests
                   WHERE RequestStatus = 'Pending' AND RequestType = @p_RequestType
                     AND (BookingID = @p_BookingID OR VehicleID = @p_VehicleID OR StockID = @p_StockID))
            THROW 50417, 'Error: a pending request for this item already exists.', 1;

        -- the CHECK constraint CK_ApprovalRequests_Details checks that the right columns are filled
        INSERT INTO Approval_Requests (RequestType, RequestedBy, BookingID, VehicleID, ToBranchID, StockID, Quantity, Amount, Reason)
        VALUES (@p_RequestType, @p_RequestedBy, @p_BookingID, @p_VehicleID, @p_ToBranchID, @p_StockID, @p_Quantity, @p_Amount, @p_Reason);

        SET @p_RequestID = SCOPE_IDENTITY();

        INSERT INTO Approval_History (RequestID, ActionBy, Action)
        VALUES (@p_RequestID, @p_RequestedBy, 'Submitted');

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


-- Procedure 06: sp_IssueParts
-- Issues spare parts to a service job. Stock is reduced by the trigger.
CREATE OR ALTER PROCEDURE sp_IssueParts
    @p_ServiceJobID INT,
    @p_StockID INT,
    @p_Quantity INT,
    @p_UserID INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @jobStatus VARCHAR(12);
    DECLARE @jobBranch INT;
    DECLARE @stockBranch INT;
    DECLARE @available INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @jobStatus = sj.JobStatus, @jobBranch = w.BranchID
        FROM Service_Jobs sj
        LEFT JOIN Workshops w ON w.WorkshopID = sj.WorkshopID
        WHERE sj.ServiceJobID = @p_ServiceJobID;

        IF @jobStatus IS NULL
            THROW 50501, 'Error: service job not found.', 1;

        IF @jobStatus NOT IN ('Assigned', 'In Progress')
            THROW 50502, 'Error: parts can only be issued to an assigned or in-progress job.', 1;

        -- lock the stock row so two issues of the same part cannot both pass the check
        SELECT @stockBranch = BranchID, @available = Quantity
        FROM Part_Stock WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
        WHERE StockID = @p_StockID;

        IF @stockBranch IS NULL
            THROW 50503, 'Error: stock item not found.', 1;

        IF @stockBranch <> @jobBranch
            THROW 50504, 'Error: this part is stocked in another branch.', 1;

        IF @p_Quantity <= 0 OR @p_Quantity > @available
            THROW 50505, 'Error: not enough parts in stock.', 1;

        INSERT INTO Inventory_Transactions (StockID, ServiceJobID, TransactionType, Quantity, Remarks)
        VALUES (@p_StockID, @p_ServiceJobID, 'Issue', @p_Quantity, 'Issued to service job');

        -- first part issued -> work has started
        UPDATE Service_Jobs SET JobStatus = 'In Progress'
        WHERE ServiceJobID = @p_ServiceJobID AND JobStatus = 'Assigned';

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


-- Procedure 07: sp_CompleteServiceJob
CREATE OR ALTER PROCEDURE sp_CompleteServiceJob
    @p_ServiceJobID INT,
    @p_ServiceCharge DECIMAL(10,2),
    @p_UserID INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @jobStatus VARCHAR(12);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @jobStatus = JobStatus
        FROM Service_Jobs WITH (UPDLOCK, ROWLOCK)
        WHERE ServiceJobID = @p_ServiceJobID;

        IF @jobStatus IS NULL
            THROW 50601, 'Error: service job not found.', 1;

        IF @jobStatus NOT IN ('Assigned', 'In Progress')
            THROW 50602, 'Error: only an assigned or in-progress job can be completed.', 1;

        IF @p_ServiceCharge < 0
            THROW 50603, 'Error: service charge cannot be negative.', 1;

        UPDATE Service_Jobs
        SET JobStatus = 'Completed', ServiceCharge = @p_ServiceCharge, CompletedAt = GETDATE()
        WHERE ServiceJobID = @p_ServiceJobID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


-- Procedure 08: sp_DeliverVehicle
-- Delivery is only allowed when the booking is fully paid.
CREATE OR ALTER PROCEDURE sp_DeliverVehicle
    @p_BookingID INT,
    @p_UserID INT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @status VARCHAR(12);
    DECLARE @netPrice DECIMAL(12,2);
    DECLARE @paid DECIMAL(12,2);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @status = BookingStatus, @netPrice = SalePrice - DiscountAmount
        FROM Bookings WITH (UPDLOCK, ROWLOCK)
        WHERE BookingID = @p_BookingID;

        IF @status IS NULL
            THROW 50701, 'Error: booking not found.', 1;

        IF @status <> 'Confirmed'
            THROW 50702, 'Error: only a confirmed booking can be delivered.', 1;

        SELECT @paid = ISNULL(SUM(Amount), 0)
        FROM Payments
        WHERE BookingID = @p_BookingID AND PaymentType <> 'Refund';

        IF @paid < @netPrice
            THROW 50703, 'Error: the booking is not fully paid yet.', 1;

        -- trigger trg_Bookings_AfterUpdate marks the car and the inquiry as Delivered
        UPDATE Bookings
        SET BookingStatus = 'Completed', DeliveryDate = GETDATE()
        WHERE BookingID = @p_BookingID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO


-- Function: fn_BookingBalance (amount still to be paid for a booking)
CREATE OR ALTER FUNCTION fn_BookingBalance(@p_BookingID INT)
RETURNS DECIMAL(12,2)
AS
BEGIN
    DECLARE @netPrice DECIMAL(12,2);
    DECLARE @paid DECIMAL(12,2);

    SELECT @netPrice = SalePrice - DiscountAmount FROM Bookings WHERE BookingID = @p_BookingID;

    SELECT @paid = ISNULL(SUM(Amount), 0)
    FROM Payments
    WHERE BookingID = @p_BookingID AND PaymentType <> 'Refund';

    RETURN ISNULL(@netPrice, 0) - @paid;
END;
GO


-- list of the procedures and functions
SELECT name AS ObjectName, type_desc AS ObjectType
FROM sys.objects
WHERE type IN ('P', 'FN')
ORDER BY type_desc, name;
GO
