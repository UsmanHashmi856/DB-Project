-- Smart Car Showroom Management System
-- Concurrency demo: SSMS query window 1
-- Open concurrency_session2.sql in a second query window. Run a part here first, then
-- run the same part in window 2 within 10 seconds (select the part and press F5).
-- Run after transactions.sql.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO

-- Part A: safe booking with UPDLOCK + HOLDLOCK (this is what sp_CreateBooking does)
-- Customer 1 (inquiry 16) wants car 3. We lock the car row, then "think" for 10 seconds.
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

-- start the transaction
BEGIN TRANSACTION;

-- lock the car row: window 2 has to wait at this point
SELECT VehicleID, VehicleStatus
FROM Vehicles WITH (UPDLOCK, HOLDLOCK, ROWLOCK)
WHERE VehicleID = 3;

-- customer is signing the papers...
WAITFOR DELAY '00:00:10';

-- book the car
INSERT INTO Bookings (InquiryID, VehicleID, SalePrice)
VALUES (16, 3, 5900000);

-- save the booking and release the lock
COMMIT TRANSACTION;

-- check who got the car
SELECT 'Window 1' AS Session, BookingID, InquiryID, VehicleID, BookingStatus FROM Bookings WHERE VehicleID = 3;
GO


-- Part B: unsafe booking without locks (to show the race condition)
-- Both windows read the car as Available, because a normal SELECT does not keep its lock.
-- Only the unique index UX_Bookings_ActiveVehicle stops the second booking.
BEGIN TRANSACTION;

-- read the status without a lock, wait 10 seconds, then book
IF (SELECT VehicleStatus FROM Vehicles WHERE VehicleID = 19) = 'Available'
BEGIN
    SELECT 'Window 1: car 19 looks Available' AS Message;

    WAITFOR DELAY '00:00:10';

    INSERT INTO Bookings (InquiryID, VehicleID, SalePrice)
    VALUES (28, 19, 5900000);
END

COMMIT TRANSACTION;
GO


-- Part C: dirty read
-- Window 1 changes a price but has not committed yet. Then it rolls back.
BEGIN TRANSACTION;

-- change the price without committing
UPDATE Vehicles SET SellingPrice = 1 WHERE VehicleID = 4;   -- wrong price, not committed

WAITFOR DELAY '00:00:10';

ROLLBACK TRANSACTION;   -- the wrong price never really existed

-- check the price after the rollback
SELECT 'Window 1' AS Session, VehicleID, SellingPrice FROM Vehicles WHERE VehicleID = 4;
GO
