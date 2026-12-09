-- Smart Car Showroom Management System
-- Database-level RBAC: roles, logins, users and permissions
-- Run after views.sql (permissions are given on the views and procedures).
--
-- Two levels of security are used:
--   1. Application level: the Streamlit app checks the username/password (bcrypt hash in
--      the Users table) and only shows the pages of that role.
--   2. Database level (this file): the app connects to SQL Server with a separate login for
--      each role. Even if someone bypasses the app, the database itself refuses what the
--      role is not allowed to do (e.g. a consultant reading purchase costs).
--
-- The passwords below are for the demo only. Change them before any real use.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- logins are created at server level, in master
USE master;
GO

-- Step 1: server logins (one per role)
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'app_admin')
    CREATE LOGIN app_admin WITH PASSWORD = 'Admin#Login2026', CHECK_POLICY = OFF;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'app_sales')
    CREATE LOGIN app_sales WITH PASSWORD = 'Sales#Login2026', CHECK_POLICY = OFF;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'app_workshop')
    CREATE LOGIN app_workshop WITH PASSWORD = 'Workshop#Login2026', CHECK_POLICY = OFF;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'app_inventory')
    CREATE LOGIN app_inventory WITH PASSWORD = 'Inventory#Login2026', CHECK_POLICY = OFF;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'app_finance')
    CREATE LOGIN app_finance WITH PASSWORD = 'Finance#Login2026', CHECK_POLICY = OFF;
-- used by the login page only: it can do nothing except run sp_GetLoginUser
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'app_login')
    CREATE LOGIN app_login WITH PASSWORD = 'Login#Only2026', CHECK_POLICY = OFF;
GO

-- users and roles are created inside the project database
USE SmartCarShowroomDB;
GO

-- Step 2: database users for the logins
DROP USER IF EXISTS app_admin;
DROP USER IF EXISTS app_sales;
DROP USER IF EXISTS app_workshop;
DROP USER IF EXISTS app_inventory;
DROP USER IF EXISTS app_finance;
DROP USER IF EXISTS app_login;
GO

-- one database user for each login
CREATE USER app_admin FOR LOGIN app_admin;
CREATE USER app_sales FOR LOGIN app_sales;
CREATE USER app_workshop FOR LOGIN app_workshop;
CREATE USER app_inventory FOR LOGIN app_inventory;
CREATE USER app_finance FOR LOGIN app_finance;
CREATE USER app_login FOR LOGIN app_login;
GO

-- Step 3: database roles (same five roles as the Roles table)
IF DATABASE_PRINCIPAL_ID('Admin_Role') IS NULL CREATE ROLE Admin_Role;
IF DATABASE_PRINCIPAL_ID('Sales_Role') IS NULL CREATE ROLE Sales_Role;
IF DATABASE_PRINCIPAL_ID('Workshop_Role') IS NULL CREATE ROLE Workshop_Role;
IF DATABASE_PRINCIPAL_ID('Inventory_Role') IS NULL CREATE ROLE Inventory_Role;
IF DATABASE_PRINCIPAL_ID('Finance_Role') IS NULL CREATE ROLE Finance_Role;
IF DATABASE_PRINCIPAL_ID('Login_Role') IS NULL CREATE ROLE Login_Role;
GO

-- put each user in its role
ALTER ROLE Admin_Role ADD MEMBER app_admin;
ALTER ROLE Sales_Role ADD MEMBER app_sales;
ALTER ROLE Workshop_Role ADD MEMBER app_workshop;
ALTER ROLE Inventory_Role ADD MEMBER app_inventory;
ALTER ROLE Finance_Role ADD MEMBER app_finance;
ALTER ROLE Login_Role ADD MEMBER app_login;
GO


-- Step 3b: login procedure
-- The login page needs the password hash of one user. Instead of giving the login
-- account SELECT on the Users table, it may only run this procedure.
-- The bcrypt hash is checked in Python, the plain password never reaches the database.
CREATE OR ALTER PROCEDURE sp_GetLoginUser
    @p_Username VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;

    SELECT u.UserID, u.FullName, u.Username, u.PasswordHash, u.IsActive,
           r.RoleName, u.BranchID, b.BranchName, sc.ConsultantID
    FROM Users u
    JOIN Roles r ON r.RoleID = u.RoleID
    LEFT JOIN Branches b ON b.BranchID = u.BranchID
    LEFT JOIN Sales_Consultants sc ON sc.UserID = u.UserID
    WHERE u.Username = @p_Username;
END;
GO


-- Step 4: permissions
-- Procedures are owned by dbo, so a role that may EXECUTE a procedure does not need
-- direct permission on the tables inside it (ownership chaining). This is how the
-- business rules in the procedures cannot be skipped.

-- Admin: full access to data and procedures, but audit records are read-only
GRANT SELECT, INSERT, UPDATE, DELETE ON SCHEMA::dbo TO Admin_Role;
GRANT EXECUTE ON SCHEMA::dbo TO Admin_Role;
GO

-- Sales consultant: customers, leads, test drives, bookings. No purchase cost, no finance.
GRANT SELECT ON Available_Vehicles_View TO Sales_Role;
GRANT SELECT ON Consultant_Lead_View TO Sales_Role;
GRANT SELECT ON Vehicle_Basic_View TO Sales_Role;
GRANT SELECT ON Car_Models TO Sales_Role;
GRANT SELECT ON Branches TO Sales_Role;
GRANT SELECT, INSERT, UPDATE ON Customers TO Sales_Role;
GRANT SELECT, INSERT, UPDATE ON Inquiries TO Sales_Role;
GRANT SELECT, INSERT, UPDATE ON Test_Drives TO Sales_Role;
GRANT SELECT, INSERT ON Consultant_Activities TO Sales_Role;
GRANT SELECT ON Bookings TO Sales_Role;
GRANT SELECT ON Approval_Requests TO Sales_Role;
GRANT EXECUTE ON sp_SubmitApproval TO Sales_Role;
GRANT SELECT ON Sales_Report_View TO Sales_Role;
GRANT EXECUTE ON sp_CreateBooking TO Sales_Role;
GRANT EXECUTE ON fn_BookingBalance TO Sales_Role;
DENY SELECT ON Vehicles TO Sales_Role;                 -- cars only through Available_Vehicles_View
DENY SELECT ON Vehicle_Profit_View TO Sales_Role;
DENY SELECT ON Finance_Summary_View TO Sales_Role;
DENY SELECT ON Branch_Inventory_View TO Sales_Role;
DENY SELECT, INSERT, UPDATE, DELETE ON Expenses TO Sales_Role;
GO

-- Workshop manager: service jobs and parts issue
GRANT SELECT ON Workshop_Job_View TO Workshop_Role;
GRANT SELECT ON Low_Stock_Parts_View TO Workshop_Role;
GRANT SELECT ON Workshops TO Workshop_Role;
GRANT SELECT ON Vehicle_Basic_View TO Workshop_Role;
GRANT SELECT ON Inventory_Transactions TO Workshop_Role;
GRANT SELECT ON Customers TO Workshop_Role;
GRANT SELECT ON Parts TO Workshop_Role;
GRANT SELECT ON Part_Stock TO Workshop_Role;
GRANT SELECT, INSERT, UPDATE ON Service_Jobs TO Workshop_Role;
GRANT SELECT ON Approval_Requests TO Workshop_Role;
GRANT EXECUTE ON sp_SubmitApproval TO Workshop_Role;
GRANT EXECUTE ON sp_IssueParts TO Workshop_Role;
GRANT EXECUTE ON sp_CompleteServiceJob TO Workshop_Role;
DENY SELECT ON Vehicle_Profit_View TO Workshop_Role;
DENY SELECT ON Finance_Summary_View TO Workshop_Role;
GO

-- Inventory manager: cars, parts and stock. Stock changes only through Inventory_Transactions.
GRANT SELECT ON Branch_Inventory_View TO Inventory_Role;
GRANT SELECT ON Low_Stock_Parts_View TO Inventory_Role;
GRANT SELECT ON Available_Vehicles_View TO Inventory_Role;
GRANT SELECT ON Branches TO Inventory_Role;
GRANT SELECT, INSERT, UPDATE ON Car_Models TO Inventory_Role;
GRANT SELECT, INSERT, UPDATE ON Vehicles TO Inventory_Role;
GRANT SELECT, INSERT, UPDATE ON Parts TO Inventory_Role;
GRANT SELECT, INSERT, UPDATE ON Accessories TO Inventory_Role;
GRANT SELECT, INSERT ON Part_Stock TO Inventory_Role;
GRANT SELECT, INSERT ON Inventory_Transactions TO Inventory_Role;
GRANT SELECT ON Approval_Requests TO Inventory_Role;
GRANT EXECUTE ON sp_SubmitApproval TO Inventory_Role;
DENY UPDATE ON Part_Stock TO Inventory_Role;            -- quantity is changed by the trigger only
DENY SELECT ON Finance_Summary_View TO Inventory_Role;
GO

-- Finance officer: payments, invoices, expenses, approvals and financial reports
GRANT SELECT ON Finance_Summary_View TO Finance_Role;
GRANT SELECT ON Vehicle_Profit_View TO Finance_Role;
GRANT SELECT ON Sales_Report_View TO Finance_Role;
GRANT SELECT ON Approval_Workflow_View TO Finance_Role;
GRANT SELECT ON Bookings TO Finance_Role;
GRANT SELECT ON Payments TO Finance_Role;
GRANT SELECT ON Invoices TO Finance_Role;
GRANT SELECT, INSERT ON Expenses TO Finance_Role;
GRANT SELECT ON Branches TO Finance_Role;
GRANT SELECT ON Approval_Requests TO Finance_Role;
GRANT SELECT ON Approval_History TO Finance_Role;
GRANT SELECT ON Customers TO Finance_Role;
GRANT SELECT ON Inquiries TO Finance_Role;
GRANT SELECT ON Vehicle_Basic_View TO Finance_Role;     -- car name / VIN on bookings and invoices (no cost)
GRANT EXECUTE ON sp_SubmitApproval TO Finance_Role;
GRANT EXECUTE ON sp_RecordPayment TO Finance_Role;
GRANT EXECUTE ON sp_ProcessApproval TO Finance_Role;
GRANT EXECUTE ON sp_DeliverVehicle TO Finance_Role;
GRANT EXECUTE ON fn_BookingBalance TO Finance_Role;
GO

-- Login account: only the login procedure
GRANT EXECUTE ON sp_GetLoginUser TO Login_Role;
GO

-- Audit logs: nobody may change or delete them (the trigger blocks it as well).
-- Only the admin can read them. New rows are added by the triggers only.
GRANT SELECT ON Audit_Logs TO Admin_Role;
DENY INSERT, UPDATE, DELETE ON Audit_Logs TO Admin_Role, Sales_Role, Workshop_Role, Inventory_Role, Finance_Role, Login_Role;
GO


-- Step 5: permission tests (EXECUTE AS runs the statements as that user)
SET NOCOUNT ON;

-- Test 01: consultant can read the safe vehicle view
EXECUTE AS USER = 'app_sales';
SELECT TOP 3 'app_sales: Available_Vehicles_View' AS Test, VehicleID, Make, ModelName, SellingPrice
FROM Available_Vehicles_View;
REVERT;
GO

-- Test 02: consultant cannot read purchase costs from the table
EXECUTE AS USER = 'app_sales';
BEGIN TRY
    SELECT VehicleID, PurchaseCost FROM Vehicles;
END TRY
BEGIN CATCH
    SELECT 'app_sales: SELECT Vehicles' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
REVERT;
GO

-- Test 03: consultant cannot read the profit or finance views
EXECUTE AS USER = 'app_sales';
BEGIN TRY
    SELECT * FROM Vehicle_Profit_View;
END TRY
BEGIN CATCH
    SELECT 'app_sales: SELECT Vehicle_Profit_View' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
BEGIN TRY
    SELECT * FROM Finance_Summary_View;
END TRY
BEGIN CATCH
    SELECT 'app_sales: SELECT Finance_Summary_View' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
REVERT;
GO

-- Test 04: consultant can INSERT and UPDATE a customer, but cannot DELETE one
EXECUTE AS USER = 'app_sales';
BEGIN TRANSACTION;
INSERT INTO Customers (FullName, CNIC, Phone) VALUES ('RBAC Test', '35202-1111111-1', '0300-0000000');
UPDATE Customers SET City = 'Lahore' WHERE CNIC = '35202-1111111-1';
SELECT 'app_sales: INSERT + UPDATE Customers' AS Test, 'ALLOWED' AS Result, FullName, City FROM Customers WHERE CNIC = '35202-1111111-1';
ROLLBACK TRANSACTION;
BEGIN TRY
    DELETE FROM Customers WHERE CustomerID = 1;
END TRY
BEGIN CATCH
    SELECT 'app_sales: DELETE Customers' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
REVERT;
GO

-- Test 05: consultant can EXECUTE sp_CreateBooking (without table rights on Vehicles),
-- but not sp_RecordPayment. The booking is rolled back so the data stays the same.
EXECUTE AS USER = 'app_sales';
BEGIN TRANSACTION;
DECLARE @bookingID INT;
DECLARE @car INT = (SELECT TOP 1 VehicleID FROM Available_Vehicles_View WHERE BranchID = 1);
DECLARE @lead INT = (SELECT TOP 1 i.InquiryID FROM Inquiries i
                     WHERE i.BranchID = 1 AND i.InquiryStatus NOT IN ('Booked', 'Delivered', 'Lost')
                       AND NOT EXISTS (SELECT 1 FROM Bookings b WHERE b.InquiryID = i.InquiryID));
EXEC sp_CreateBooking @p_InquiryID = @lead, @p_VehicleID = @car, @p_BookingID = @bookingID OUTPUT;
SELECT 'app_sales: EXECUTE sp_CreateBooking' AS Test, 'ALLOWED' AS Result, @bookingID AS BookingID;
ROLLBACK TRANSACTION;
BEGIN TRY
    DECLARE @inv VARCHAR(25);
    EXEC sp_RecordPayment @p_BookingID = 9, @p_Amount = 1000, @p_PaymentType = 'Remaining',
         @p_PaymentMethod = 'Cash', @p_InvoiceNumber = @inv OUTPUT;
END TRY
BEGIN CATCH
    SELECT 'app_sales: EXECUTE sp_RecordPayment' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
REVERT;
GO

-- Test 06: finance can read the finance view; workshop cannot
EXECUTE AS USER = 'app_finance';
SELECT TOP 3 'app_finance: Finance_Summary_View' AS Test, BranchName, YearNo, MonthNo, Income, Expenses
FROM Finance_Summary_View ORDER BY Income DESC;
REVERT;

-- workshop manager tries the finance view
EXECUTE AS USER = 'app_workshop';
BEGIN TRY
    SELECT * FROM Finance_Summary_View;
END TRY
BEGIN CATCH
    SELECT 'app_workshop: SELECT Finance_Summary_View' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
REVERT;
GO

-- Test 07: inventory manager cannot change stock quantity directly
EXECUTE AS USER = 'app_inventory';
BEGIN TRY
    UPDATE Part_Stock SET Quantity = 999 WHERE StockID = 1;
END TRY
BEGIN CATCH
    SELECT 'app_inventory: UPDATE Part_Stock' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
REVERT;
GO

-- Test 08: even the admin cannot delete audit records
EXECUTE AS USER = 'app_admin';
SELECT 'app_admin: SELECT Audit_Logs' AS Test, COUNT(*) AS AuditRows FROM Audit_Logs;
BEGIN TRY
    DELETE FROM Audit_Logs;
END TRY
BEGIN CATCH
    SELECT 'app_admin: DELETE Audit_Logs' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
REVERT;
GO

-- Test 09: the login account can run the login procedure but cannot read the Users table
EXECUTE AS USER = 'app_login';
EXEC sp_GetLoginUser @p_Username = 'admin';
BEGIN TRY
    SELECT Username, PasswordHash FROM Users;
END TRY
BEGIN CATCH
    SELECT 'app_login: SELECT Users' AS Test, 'DENIED' AS Result, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
REVERT;
GO

-- summary of the permissions given to each role
SELECT pr.name AS RoleName, pe.permission_name AS Permission, pe.state_desc AS State,
       ISNULL(OBJECT_NAME(pe.major_id), 'SCHEMA dbo') AS ObjectName
FROM sys.database_permissions pe
JOIN sys.database_principals pr ON pr.principal_id = pe.grantee_principal_id
WHERE pr.name LIKE '%[_]Role'
ORDER BY pr.name, ObjectName, pe.permission_name;
GO
