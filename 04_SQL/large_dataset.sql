-- Smart Car Showroom Management System
-- Large data set for the performance tests (indexing and view experiments).
-- Run after ddl.sql and dml.sql. It adds about 20,000 customers, 50,000 vehicles,
-- 100,000 inquiries, 20,000 bookings and 20,000 payments.
-- Generated rows are easy to spot: customer names start with 'Test Customer'
-- and VIN numbers start with 'GEN'.
-- To go back to only the demo data, run ddl.sql and dml.sql again.
-- Triggers are switched off during this bulk load (like a normal bulk import) and switched
-- on again at the end, otherwise 100,000 single-row trigger calls would make it very slow.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- use the project database
USE SmartCarShowroomDB;
GO

-- hide row counts and cancel everything if any statement fails
SET NOCOUNT ON;
SET XACT_ABORT ON;

-- loop counter, random number and start time
DECLARE @i INT;
DECLARE @r INT;
DECLARE @start DATETIME = GETDATE();

-- switch off the triggers for the bulk load (no error if triggers.sql has not been run yet)
ALTER TABLE Inquiries DISABLE TRIGGER ALL;
ALTER TABLE Bookings DISABLE TRIGGER ALL;
ALTER TABLE Payments DISABLE TRIGGER ALL;
ALTER TABLE Vehicles DISABLE TRIGGER ALL;

-- all inserts run in one transaction
BEGIN TRANSACTION;

-- 20,000 test customers
SET @i = 1;
WHILE @i <= 20000
BEGIN
    INSERT INTO Customers (FullName, CNIC, Phone, Email, City, RegisteredAt)
    VALUES (
        'Test Customer ' + CAST(@i AS VARCHAR(10)),
        '99999-' + RIGHT('0000000' + CAST(@i AS VARCHAR(7)), 7) + '-1',
        '0399-' + RIGHT('0000000' + CAST(@i AS VARCHAR(7)), 7),
        NULL,
        CHOOSE(1 + @i % 5, 'Lahore', 'Islamabad', 'Karachi', 'Rawalpindi', 'Faisalabad'),
        DATEADD(DAY, -(ABS(CHECKSUM(NEWID())) % 730), GETDATE())
    );
    SET @i = @i + 1;
END

-- 50,000 test cars
SET @i = 1;
WHILE @i <= 50000
BEGIN
    INSERT INTO Vehicles (CarModelID, BranchID, VIN, Colour, ManufactureYear, Mileage, PurchaseCost, SellingPrice,
                          VehicleCondition, VehicleStatus, StockInDate)
    VALUES (
        1 + ABS(CHECKSUM(NEWID())) % 14,
        1 + ABS(CHECKSUM(NEWID())) % 5,
        'GEN' + RIGHT('00000000000000' + CAST(@i AS VARCHAR(14)), 14),
        CHOOSE(1 + @i % 5, 'Super White', 'Silver Metallic', 'Graphite Grey', 'Attitude Black', 'Burgundy Red'),
        2018 + ABS(CHECKSUM(NEWID())) % 9,
        0,
        3000000 + (ABS(CHECKSUM(NEWID())) % 120) * 100000,
        3300000 + (ABS(CHECKSUM(NEWID())) % 120) * 100000,
        'New',
        CASE
            WHEN @i % 20 = 0 THEN 'Reserved'
            WHEN @i % 10 = 0 THEN 'Sold'
            WHEN @i % 100 < 15 THEN 'Available'
            ELSE 'Delivered'
        END,
        DATEADD(DAY, -(ABS(CHECKSUM(NEWID())) % 730), GETDATE())
    );
    SET @i = @i + 1;
END

-- first generated customer, used to link the inquiries
DECLARE @firstCustomer INT = (SELECT MIN(CustomerID) FROM Customers WHERE FullName LIKE 'Test Customer%');

-- 100,000 test inquiries
SET @i = 1;
WHILE @i <= 100000
BEGIN
    -- one random number per row, split into parts for the different columns
    SET @r = ABS(CHECKSUM(NEWID()));

    INSERT INTO Inquiries (CustomerID, BranchID, CarModelID, ConsultantID, InquiryType, InquirySource, Priority,
                           InquiryStatus, InquiryDate)
    VALUES (
        @firstCustomer + ABS(CHECKSUM(NEWID())) % 20000,
        1 + ABS(CHECKSUM(NEWID())) % 5,
        1 + ABS(CHECKSUM(NEWID())) % 14,
        1 + ABS(CHECKSUM(NEWID())) % 8,
        CHOOSE(1 + @r % 4, 'Test Drive', 'Purchase', 'Trade-In', 'Service Appointment'),
        CHOOSE(1 + (@r / 4) % 4, 'Website', 'Mobile App', 'Call Centre', 'Walk-in'),
        CHOOSE(1 + (@r / 16) % 3, 'Hot', 'Warm', 'Cold'),
        CHOOSE(1 + (@r / 48) % 7, 'New', 'Contacted', 'Test Drive', 'Negotiation', 'Booked', 'Delivered', 'Lost'),
        DATEADD(MINUTE, -(ABS(CHECKSUM(NEWID())) % 1051200), GETDATE())
    );
    SET @i = @i + 1;
END

-- first generated inquiry and car, used for the bookings
DECLARE @firstInquiry INT = (SELECT MIN(InquiryID) FROM Inquiries WHERE CustomerID >= @firstCustomer);
DECLARE @firstVehicle INT = (SELECT MIN(VehicleID) FROM Vehicles WHERE VIN LIKE 'GEN%');
DECLARE @bookingID INT;
DECLARE @price DECIMAL(12,2);

-- 20,000 bookings, each with one full payment
SET @i = 0;
WHILE @i < 20000
BEGIN
    SET @price = 3300000 + (ABS(CHECKSUM(NEWID())) % 120) * 100000;
    SET @r = ABS(CHECKSUM(NEWID()));

    -- insert the booking
    INSERT INTO Bookings (InquiryID, VehicleID, BookingDate, SalePrice, DiscountAmount, BookingStatus)
    VALUES (@firstInquiry + @i, @firstVehicle + @i, DATEADD(DAY, -(ABS(CHECKSUM(NEWID())) % 730), GETDATE()),
            @price, 0, 'Completed');

    SET @bookingID = SCOPE_IDENTITY();

    -- insert its full payment
    INSERT INTO Payments (BookingID, Amount, PaymentType, PaymentMethod, PaymentDate)
    VALUES (@bookingID, @price, 'Full',
            CHOOSE(1 + @r % 4, 'Cash', 'Bank Transfer', 'Bank Leasing', 'Installments'),
            DATEADD(MINUTE, -(ABS(CHECKSUM(NEWID())) % 1051200), GETDATE()));

    SET @i = @i + 1;
END

-- the generated bookings are completed sales, so their cars are marked as delivered
UPDATE Vehicles
SET VehicleStatus = 'Delivered'
WHERE VehicleID BETWEEN @firstVehicle AND @firstVehicle + 19999;

-- save all the generated rows
COMMIT TRANSACTION;

-- switch the triggers on again
ALTER TABLE Inquiries ENABLE TRIGGER ALL;
ALTER TABLE Bookings ENABLE TRIGGER ALL;
ALTER TABLE Payments ENABLE TRIGGER ALL;
ALTER TABLE Vehicles ENABLE TRIGGER ALL;

-- how long the load took
SELECT DATEDIFF(SECOND, @start, GETDATE()) AS SecondsTaken;

-- check: number of rows after the load
SELECT 'Customers' AS TableName, COUNT(*) AS TotalRows FROM Customers
UNION ALL SELECT 'Vehicles', COUNT(*) FROM Vehicles
UNION ALL SELECT 'Inquiries', COUNT(*) FROM Inquiries
UNION ALL SELECT 'Bookings', COUNT(*) FROM Bookings
UNION ALL SELECT 'Payments', COUNT(*) FROM Payments;
GO
