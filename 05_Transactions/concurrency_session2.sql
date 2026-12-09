-- Smart Car Showroom Management System
-- Concurrency demo: SSMS query window 2
-- Run each part here while the same part of concurrency_session1.sql is still running.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO

-- Part A: customer 2 (inquiry 21) tries to book the same car 3 through the procedure.
-- Expected: this window waits until window 1 commits, then gets error 50102
-- "this vehicle is not available any more". Only one booking succeeds.
BEGIN TRY
    DECLARE @bookingID INT;

    EXEC sp_CreateBooking @p_InquiryID = 21, @p_VehicleID = 3, @p_BookingID = @bookingID OUTPUT;

    SELECT 'Window 2: booking created' AS Result, @bookingID AS BookingID;
END TRY
BEGIN CATCH
    SELECT 'Window 2: booking refused' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- check who got the car
SELECT 'Window 2' AS Session, BookingID, InquiryID, VehicleID, BookingStatus FROM Bookings WHERE VehicleID = 3;
GO


-- Part B: the same unsafe code for customer 2 (inquiry 34) on car 19.
-- Expected: window 2 also sees "Available" (race condition), but its insert fails on the
-- unique index, so the car is still not sold twice.
BEGIN TRY
    BEGIN TRANSACTION;

    IF (SELECT VehicleStatus FROM Vehicles WHERE VehicleID = 19) = 'Available'
    BEGIN
        SELECT 'Window 2: car 19 looks Available' AS Message;

        WAITFOR DELAY '00:00:10';

        INSERT INTO Bookings (InquiryID, VehicleID, SalePrice)
        VALUES (34, 19, 5900000);
    END

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    SELECT 'Window 2: booking refused' AS Result, ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- check that car 19 has only one booking
SELECT 'Window 2' AS Session, BookingID, InquiryID, VehicleID, BookingStatus FROM Bookings WHERE VehicleID = 19;
GO


-- Part C: dirty read vs READ COMMITTED
-- READ UNCOMMITTED shows the price 1 that window 1 has not committed (dirty read).
-- READ COMMITTED waits for window 1 to finish and shows the real price.
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
SELECT 'READ UNCOMMITTED (dirty read)' AS IsolationLevel, VehicleID, SellingPrice FROM Vehicles WHERE VehicleID = 4;

-- now read the same row with READ COMMITTED
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
SELECT 'READ COMMITTED' AS IsolationLevel, VehicleID, SellingPrice FROM Vehicles WHERE VehicleID = 4;
GO
