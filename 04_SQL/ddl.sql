-- Smart Car Showroom Management System
-- DDL script: creates the database, all tables, keys and constraints.
-- Run this first in SSMS.

-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO

-- switch to master so we can drop and create the database
USE master;
GO

-- drop the old database if it already exists (so the script can be run again)
IF DB_ID('SmartCarShowroomDB') IS NOT NULL
BEGIN
    ALTER DATABASE SmartCarShowroomDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SmartCarShowroomDB;
END
GO

-- create a fresh empty database
CREATE DATABASE SmartCarShowroomDB;
GO

-- use the new database for all tables below
USE SmartCarShowroomDB;
GO


-- Roles: the five user roles of the system
CREATE TABLE Roles (
    RoleID INT IDENTITY(1,1) NOT NULL,
    RoleName VARCHAR(30) NOT NULL,
    Description VARCHAR(150) NULL,
    CONSTRAINT PK_Roles PRIMARY KEY (RoleID),
    CONSTRAINT UQ_Roles_RoleName UNIQUE (RoleName),
    CONSTRAINT CK_Roles_RoleName CHECK (RoleName IN ('Administrator', 'Sales Consultant', 'Workshop Manager', 'Inventory Manager', 'Finance Officer'))
);
GO

-- Branches: showroom branches in different cities
CREATE TABLE Branches (
    BranchID INT IDENTITY(1,1) NOT NULL,
    BranchName VARCHAR(80) NOT NULL,
    City VARCHAR(50) NOT NULL,
    Address VARCHAR(200) NULL,
    Phone VARCHAR(20) NULL,
    MonthlyBudget DECIMAL(12,2) NOT NULL CONSTRAINT DF_Branches_MonthlyBudget DEFAULT 0,
    IsActive BIT NOT NULL CONSTRAINT DF_Branches_IsActive DEFAULT 1,
    CONSTRAINT PK_Branches PRIMARY KEY (BranchID),
    CONSTRAINT UQ_Branches_BranchName UNIQUE (BranchName),
    CONSTRAINT CK_Branches_MonthlyBudget CHECK (MonthlyBudget >= 0)
);
GO

-- Users: login accounts of all staff
CREATE TABLE Users (
    UserID INT IDENTITY(1,1) NOT NULL,
    FullName VARCHAR(100) NOT NULL,
    Username VARCHAR(50) NOT NULL,
    PasswordHash VARCHAR(255) NOT NULL,
    Email VARCHAR(100) NOT NULL,
    Phone VARCHAR(20) NULL,
    RoleID INT NOT NULL,
    BranchID INT NULL,
    IsActive BIT NOT NULL CONSTRAINT DF_Users_IsActive DEFAULT 1,
    CreatedAt DATETIME NOT NULL CONSTRAINT DF_Users_CreatedAt DEFAULT GETDATE(),
    CONSTRAINT PK_Users PRIMARY KEY (UserID),
    CONSTRAINT UQ_Users_Username UNIQUE (Username),
    CONSTRAINT UQ_Users_Email UNIQUE (Email),
    CONSTRAINT FK_Users_Roles FOREIGN KEY (RoleID) REFERENCES Roles(RoleID),
    CONSTRAINT FK_Users_Branches FOREIGN KEY (BranchID) REFERENCES Branches(BranchID)
);
GO

-- Sales_Consultants: extra details of users who are consultants
CREATE TABLE Sales_Consultants (
    ConsultantID INT IDENTITY(1,1) NOT NULL,
    UserID INT NOT NULL,
    Specialization VARCHAR(30) NOT NULL,
    ConsultantStatus VARCHAR(15) NOT NULL CONSTRAINT DF_SalesConsultants_Status DEFAULT 'Available',
    DiscountLimit DECIMAL(12,2) NOT NULL CONSTRAINT DF_SalesConsultants_DiscountLimit DEFAULT 50000,
    HireDate DATE NOT NULL CONSTRAINT DF_SalesConsultants_HireDate DEFAULT GETDATE(),
    CONSTRAINT PK_Sales_Consultants PRIMARY KEY (ConsultantID),
    CONSTRAINT UQ_SalesConsultants_UserID UNIQUE (UserID),
    CONSTRAINT FK_SalesConsultants_Users FOREIGN KEY (UserID) REFERENCES Users(UserID) ON DELETE CASCADE,
    CONSTRAINT CK_SalesConsultants_Specialization CHECK (Specialization IN ('New Cars', 'Used Cars', 'Commercial Vehicles', 'Car Financing')),
    CONSTRAINT CK_SalesConsultants_Status CHECK (ConsultantStatus IN ('Available', 'Assigned', 'Busy', 'Completed')),
    CONSTRAINT CK_SalesConsultants_DiscountLimit CHECK (DiscountLimit >= 0)
);
GO

-- Customers: people who visit or contact the showroom
CREATE TABLE Customers (
    CustomerID INT IDENTITY(1,1) NOT NULL,
    FullName VARCHAR(100) NOT NULL,
    CNIC VARCHAR(15) NOT NULL,
    Phone VARCHAR(20) NOT NULL,
    Email VARCHAR(100) NULL,
    Address VARCHAR(200) NULL,
    City VARCHAR(50) NULL,
    RegisteredAt DATETIME NOT NULL CONSTRAINT DF_Customers_RegisteredAt DEFAULT GETDATE(),
    CONSTRAINT PK_Customers PRIMARY KEY (CustomerID),
    CONSTRAINT UQ_Customers_CNIC UNIQUE (CNIC),
    CONSTRAINT UQ_Customers_Phone UNIQUE (Phone),
    CONSTRAINT CK_Customers_CNIC CHECK (CNIC LIKE '[0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9]')
);
GO

-- Car_Models: make, model and variant of cars we sell
CREATE TABLE Car_Models (
    CarModelID INT IDENTITY(1,1) NOT NULL,
    Make VARCHAR(40) NOT NULL,
    ModelName VARCHAR(40) NOT NULL,
    Variant VARCHAR(40) NOT NULL,
    BodyType VARCHAR(25) NULL,
    FuelType VARCHAR(15) NULL,
    EngineCC INT NULL,
    CONSTRAINT PK_Car_Models PRIMARY KEY (CarModelID),
    CONSTRAINT UQ_CarModels_MakeModelVariant UNIQUE (Make, ModelName, Variant),
    CONSTRAINT CK_CarModels_BodyType CHECK (BodyType IN ('Sedan', 'Hatchback', 'SUV', 'Crossover', 'Pickup', 'Van')),
    CONSTRAINT CK_CarModels_FuelType CHECK (FuelType IN ('Petrol', 'Diesel', 'Hybrid', 'Electric')),
    CONSTRAINT CK_CarModels_EngineCC CHECK (EngineCC > 0)
);
GO

-- Vehicles: every physical car in stock (one row per VIN)
CREATE TABLE Vehicles (
    VehicleID INT IDENTITY(1,1) NOT NULL,
    CarModelID INT NOT NULL,
    BranchID INT NOT NULL,
    VIN VARCHAR(17) NOT NULL,
    Colour VARCHAR(30) NOT NULL,
    ManufactureYear INT NOT NULL,
    Mileage INT NOT NULL CONSTRAINT DF_Vehicles_Mileage DEFAULT 0,
    PurchaseCost DECIMAL(12,2) NOT NULL,
    SellingPrice DECIMAL(12,2) NOT NULL,
    VehicleCondition VARCHAR(10) NOT NULL CONSTRAINT DF_Vehicles_Condition DEFAULT 'New',
    VehicleStatus VARCHAR(12) NOT NULL CONSTRAINT DF_Vehicles_Status DEFAULT 'Available',
    TradeInValue DECIMAL(12,2) NULL,
    StockInDate DATE NOT NULL CONSTRAINT DF_Vehicles_StockInDate DEFAULT GETDATE(),
    CONSTRAINT PK_Vehicles PRIMARY KEY (VehicleID),
    CONSTRAINT UQ_Vehicles_VIN UNIQUE (VIN),
    CONSTRAINT FK_Vehicles_CarModels FOREIGN KEY (CarModelID) REFERENCES Car_Models(CarModelID),
    CONSTRAINT FK_Vehicles_Branches FOREIGN KEY (BranchID) REFERENCES Branches(BranchID),
    CONSTRAINT CK_Vehicles_Year CHECK (ManufactureYear BETWEEN 1990 AND YEAR(GETDATE()) + 1),
    CONSTRAINT CK_Vehicles_Mileage CHECK (Mileage >= 0),
    CONSTRAINT CK_Vehicles_PurchaseCost CHECK (PurchaseCost > 0),
    CONSTRAINT CK_Vehicles_SellingPrice CHECK (SellingPrice > 0),
    CONSTRAINT CK_Vehicles_Condition CHECK (VehicleCondition IN ('New', 'Used', 'Trade-In')),
    CONSTRAINT CK_Vehicles_Status CHECK (VehicleStatus IN ('Available', 'Reserved', 'Sold', 'Delivered')),
    CONSTRAINT CK_Vehicles_TradeInValue CHECK (TradeInValue >= 0)
);
GO

-- Inquiries: customer leads (purchase inquiry or service appointment)
CREATE TABLE Inquiries (
    InquiryID INT IDENTITY(1,1) NOT NULL,
    CustomerID INT NOT NULL,
    BranchID INT NOT NULL,
    CarModelID INT NULL,
    ConsultantID INT NULL,
    InquiryType VARCHAR(20) NOT NULL,
    InquirySource VARCHAR(15) NOT NULL CONSTRAINT DF_Inquiries_Source DEFAULT 'Walk-in',
    Priority VARCHAR(10) NOT NULL CONSTRAINT DF_Inquiries_Priority DEFAULT 'Warm',
    InquiryStatus VARCHAR(15) NOT NULL CONSTRAINT DF_Inquiries_Status DEFAULT 'New',
    InquiryDate DATETIME NOT NULL CONSTRAINT DF_Inquiries_InquiryDate DEFAULT GETDATE(),
    Notes VARCHAR(300) NULL,
    CONSTRAINT PK_Inquiries PRIMARY KEY (InquiryID),
    CONSTRAINT FK_Inquiries_Customers FOREIGN KEY (CustomerID) REFERENCES Customers(CustomerID),
    CONSTRAINT FK_Inquiries_Branches FOREIGN KEY (BranchID) REFERENCES Branches(BranchID),
    CONSTRAINT FK_Inquiries_CarModels FOREIGN KEY (CarModelID) REFERENCES Car_Models(CarModelID),
    CONSTRAINT FK_Inquiries_SalesConsultants FOREIGN KEY (ConsultantID) REFERENCES Sales_Consultants(ConsultantID) ON DELETE SET NULL,
    CONSTRAINT CK_Inquiries_Type CHECK (InquiryType IN ('Test Drive', 'Purchase', 'Trade-In', 'Service Appointment')),
    CONSTRAINT CK_Inquiries_Source CHECK (InquirySource IN ('Website', 'Mobile App', 'Call Centre', 'Walk-in')),
    CONSTRAINT CK_Inquiries_Priority CHECK (Priority IN ('Hot', 'Warm', 'Cold')),
    CONSTRAINT CK_Inquiries_Status CHECK (InquiryStatus IN ('New', 'Contacted', 'Test Drive', 'Negotiation', 'Booked', 'Delivered', 'Lost'))
);
GO

-- Consultant_Activities: follow-up history of each lead
CREATE TABLE Consultant_Activities (
    ActivityID INT IDENTITY(1,1) NOT NULL,
    ConsultantID INT NOT NULL,
    InquiryID INT NOT NULL,
    ActivityType VARCHAR(25) NOT NULL,
    ActivityDate DATETIME NOT NULL CONSTRAINT DF_ConsultantActivities_Date DEFAULT GETDATE(),
    Notes VARCHAR(300) NULL,
    CONSTRAINT PK_Consultant_Activities PRIMARY KEY (ActivityID),
    CONSTRAINT FK_ConsultantActivities_SalesConsultants FOREIGN KEY (ConsultantID) REFERENCES Sales_Consultants(ConsultantID),
    CONSTRAINT FK_ConsultantActivities_Inquiries FOREIGN KEY (InquiryID) REFERENCES Inquiries(InquiryID) ON DELETE CASCADE,
    CONSTRAINT CK_ConsultantActivities_Type CHECK (ActivityType IN ('Assigned', 'Call', 'Visit', 'Test Drive', 'Follow Up', 'Negotiation', 'Closed'))
);
GO

-- Test_Drives: test drives booked for an inquiry
CREATE TABLE Test_Drives (
    TestDriveID INT IDENTITY(1,1) NOT NULL,
    InquiryID INT NOT NULL,
    VehicleID INT NOT NULL,
    ScheduledAt DATETIME NOT NULL,
    TestDriveStatus VARCHAR(12) NOT NULL CONSTRAINT DF_TestDrives_Status DEFAULT 'Scheduled',
    Feedback VARCHAR(300) NULL,
    CONSTRAINT PK_Test_Drives PRIMARY KEY (TestDriveID),
    CONSTRAINT FK_TestDrives_Inquiries FOREIGN KEY (InquiryID) REFERENCES Inquiries(InquiryID) ON DELETE CASCADE,
    CONSTRAINT FK_TestDrives_Vehicles FOREIGN KEY (VehicleID) REFERENCES Vehicles(VehicleID),
    CONSTRAINT CK_TestDrives_Status CHECK (TestDriveStatus IN ('Scheduled', 'Completed', 'Cancelled'))
);
GO

-- Bookings: a car booked by a customer through an inquiry
CREATE TABLE Bookings (
    BookingID INT IDENTITY(1,1) NOT NULL,
    InquiryID INT NOT NULL,
    VehicleID INT NOT NULL,
    BookingDate DATETIME NOT NULL CONSTRAINT DF_Bookings_BookingDate DEFAULT GETDATE(),
    SalePrice DECIMAL(12,2) NOT NULL,
    DiscountAmount DECIMAL(12,2) NOT NULL CONSTRAINT DF_Bookings_Discount DEFAULT 0,
    BookingStatus VARCHAR(12) NOT NULL CONSTRAINT DF_Bookings_Status DEFAULT 'Confirmed',
    DeliveryDate DATE NULL,
    CONSTRAINT PK_Bookings PRIMARY KEY (BookingID),
    CONSTRAINT UQ_Bookings_InquiryID UNIQUE (InquiryID),
    CONSTRAINT FK_Bookings_Inquiries FOREIGN KEY (InquiryID) REFERENCES Inquiries(InquiryID),
    CONSTRAINT FK_Bookings_Vehicles FOREIGN KEY (VehicleID) REFERENCES Vehicles(VehicleID),
    CONSTRAINT CK_Bookings_SalePrice CHECK (SalePrice > 0),
    CONSTRAINT CK_Bookings_Discount CHECK (DiscountAmount >= 0 AND DiscountAmount < SalePrice),
    CONSTRAINT CK_Bookings_Status CHECK (BookingStatus IN ('Confirmed', 'Cancelled', 'Completed'))
);
GO

-- only one confirmed (live) booking is allowed for the same vehicle
CREATE UNIQUE INDEX UX_Bookings_ActiveVehicle ON Bookings(VehicleID) WHERE BookingStatus = 'Confirmed';
GO

-- Payments: advance, installment, full payment or refund of a booking
CREATE TABLE Payments (
    PaymentID INT IDENTITY(1,1) NOT NULL,
    BookingID INT NOT NULL,
    Amount DECIMAL(12,2) NOT NULL,
    PaymentType VARCHAR(12) NOT NULL,
    PaymentMethod VARCHAR(20) NOT NULL,
    BankName VARCHAR(60) NULL,
    ReferenceNo VARCHAR(40) NULL,
    PaymentDate DATETIME NOT NULL CONSTRAINT DF_Payments_PaymentDate DEFAULT GETDATE(),
    CONSTRAINT PK_Payments PRIMARY KEY (PaymentID),
    CONSTRAINT FK_Payments_Bookings FOREIGN KEY (BookingID) REFERENCES Bookings(BookingID),
    CONSTRAINT CK_Payments_Amount CHECK (Amount > 0),
    CONSTRAINT CK_Payments_Type CHECK (PaymentType IN ('Advance', 'Remaining', 'Full', 'Refund')),
    CONSTRAINT CK_Payments_Method CHECK (PaymentMethod IN ('Cash', 'Bank Transfer', 'Bank Leasing', 'Installments'))
);
GO

-- Invoices: one invoice per payment
CREATE TABLE Invoices (
    InvoiceID INT IDENTITY(1,1) NOT NULL,
    PaymentID INT NOT NULL,
    InvoiceNumber VARCHAR(25) NOT NULL,
    InvoiceDate DATETIME NOT NULL CONSTRAINT DF_Invoices_InvoiceDate DEFAULT GETDATE(),
    CONSTRAINT PK_Invoices PRIMARY KEY (InvoiceID),
    CONSTRAINT UQ_Invoices_PaymentID UNIQUE (PaymentID),
    CONSTRAINT UQ_Invoices_InvoiceNumber UNIQUE (InvoiceNumber),
    CONSTRAINT FK_Invoices_Payments FOREIGN KEY (PaymentID) REFERENCES Payments(PaymentID)
);
GO

-- Expenses: branch expenses for the finance reports
CREATE TABLE Expenses (
    ExpenseID INT IDENTITY(1,1) NOT NULL,
    BranchID INT NOT NULL,
    Category VARCHAR(25) NOT NULL,
    Amount DECIMAL(12,2) NOT NULL,
    ExpenseDate DATE NOT NULL CONSTRAINT DF_Expenses_ExpenseDate DEFAULT GETDATE(),
    Description VARCHAR(200) NULL,
    CONSTRAINT PK_Expenses PRIMARY KEY (ExpenseID),
    CONSTRAINT FK_Expenses_Branches FOREIGN KEY (BranchID) REFERENCES Branches(BranchID),
    CONSTRAINT CK_Expenses_Category CHECK (Category IN ('Procurement', 'Transport', 'Commission', 'Workshop', 'Utilities', 'Other')),
    CONSTRAINT CK_Expenses_Amount CHECK (Amount > 0)
);
GO

-- Parts: spare parts catalogue
CREATE TABLE Parts (
    PartID INT IDENTITY(1,1) NOT NULL,
    PartNumber VARCHAR(30) NOT NULL,
    PartName VARCHAR(80) NOT NULL,
    Category VARCHAR(15) NOT NULL,
    UnitPrice DECIMAL(10,2) NOT NULL,
    CONSTRAINT PK_Parts PRIMARY KEY (PartID),
    CONSTRAINT UQ_Parts_PartNumber UNIQUE (PartNumber),
    CONSTRAINT CK_Parts_Category CHECK (Category IN ('Spare Part', 'Accessory')),
    CONSTRAINT CK_Parts_UnitPrice CHECK (UnitPrice > 0)
);
GO

-- Accessories: parts that are also sold as accessories (sub-type of Parts)
CREATE TABLE Accessories (
    PartID INT NOT NULL,
    AccessoryType VARCHAR(20) NOT NULL,
    WarrantyMonths INT NOT NULL CONSTRAINT DF_Accessories_Warranty DEFAULT 0,
    CONSTRAINT PK_Accessories PRIMARY KEY (PartID),
    CONSTRAINT FK_Accessories_Parts FOREIGN KEY (PartID) REFERENCES Parts(PartID) ON DELETE CASCADE,
    CONSTRAINT CK_Accessories_Type CHECK (AccessoryType IN ('Floor Mats', 'Alloy Rims', 'Dash Cam', 'Seat Covers', 'Other')),
    CONSTRAINT CK_Accessories_Warranty CHECK (WarrantyMonths >= 0)
);
GO

-- Part_Stock: quantity of each part in each branch
CREATE TABLE Part_Stock (
    StockID INT IDENTITY(1,1) NOT NULL,
    PartID INT NOT NULL,
    BranchID INT NOT NULL,
    Quantity INT NOT NULL CONSTRAINT DF_PartStock_Quantity DEFAULT 0,
    ReorderLevel INT NOT NULL CONSTRAINT DF_PartStock_ReorderLevel DEFAULT 5,
    CONSTRAINT PK_Part_Stock PRIMARY KEY (StockID),
    CONSTRAINT UQ_PartStock_PartBranch UNIQUE (PartID, BranchID),
    CONSTRAINT FK_PartStock_Parts FOREIGN KEY (PartID) REFERENCES Parts(PartID),
    CONSTRAINT FK_PartStock_Branches FOREIGN KEY (BranchID) REFERENCES Branches(BranchID),
    CONSTRAINT CK_PartStock_Quantity CHECK (Quantity >= 0),
    CONSTRAINT CK_PartStock_ReorderLevel CHECK (ReorderLevel >= 0)
);
GO

-- Workshops: service workshop of each branch
CREATE TABLE Workshops (
    WorkshopID INT IDENTITY(1,1) NOT NULL,
    BranchID INT NOT NULL,
    WorkshopName VARCHAR(80) NOT NULL,
    BayCapacity INT NOT NULL,
    Phone VARCHAR(20) NULL,
    IsActive BIT NOT NULL CONSTRAINT DF_Workshops_IsActive DEFAULT 1,
    CONSTRAINT PK_Workshops PRIMARY KEY (WorkshopID),
    CONSTRAINT UQ_Workshops_WorkshopName UNIQUE (WorkshopName),
    CONSTRAINT FK_Workshops_Branches FOREIGN KEY (BranchID) REFERENCES Branches(BranchID),
    CONSTRAINT CK_Workshops_BayCapacity CHECK (BayCapacity > 0)
);
GO

-- Service_Jobs: repair and service jobs in the workshops
CREATE TABLE Service_Jobs (
    ServiceJobID INT IDENTITY(1,1) NOT NULL,
    WorkshopID INT NULL,
    CustomerID INT NOT NULL,
    VehicleID INT NULL,
    VehicleRegNo VARCHAR(20) NULL,
    JobDescription VARCHAR(300) NOT NULL,
    JobPriority VARCHAR(10) NOT NULL CONSTRAINT DF_ServiceJobs_Priority DEFAULT 'Normal',
    JobStatus VARCHAR(12) NOT NULL CONSTRAINT DF_ServiceJobs_Status DEFAULT 'Pending',
    ServiceCharge DECIMAL(10,2) NOT NULL CONSTRAINT DF_ServiceJobs_Charge DEFAULT 0,
    CreatedAt DATETIME NOT NULL CONSTRAINT DF_ServiceJobs_CreatedAt DEFAULT GETDATE(),
    DueDate DATE NULL,
    CompletedAt DATETIME NULL,
    CONSTRAINT PK_Service_Jobs PRIMARY KEY (ServiceJobID),
    CONSTRAINT FK_ServiceJobs_Workshops FOREIGN KEY (WorkshopID) REFERENCES Workshops(WorkshopID),
    CONSTRAINT FK_ServiceJobs_Customers FOREIGN KEY (CustomerID) REFERENCES Customers(CustomerID),
    CONSTRAINT FK_ServiceJobs_Vehicles FOREIGN KEY (VehicleID) REFERENCES Vehicles(VehicleID),
    CONSTRAINT CK_ServiceJobs_Priority CHECK (JobPriority IN ('Normal', 'Urgent', 'Warranty')),
    CONSTRAINT CK_ServiceJobs_Status CHECK (JobStatus IN ('Pending', 'Assigned', 'In Progress', 'Completed', 'Cancelled')),
    CONSTRAINT CK_ServiceJobs_Charge CHECK (ServiceCharge >= 0),
    CONSTRAINT CK_ServiceJobs_Vehicle CHECK (VehicleID IS NOT NULL OR VehicleRegNo IS NOT NULL),
    CONSTRAINT CK_ServiceJobs_CompletedAt CHECK (CompletedAt IS NULL OR CompletedAt >= CreatedAt)
);
GO

-- Inventory_Transactions: every stock movement of parts (in, out, transfer)
CREATE TABLE Inventory_Transactions (
    TransactionID INT IDENTITY(1,1) NOT NULL,
    StockID INT NOT NULL,
    ServiceJobID INT NULL,
    TransactionType VARCHAR(12) NOT NULL,
    Quantity INT NOT NULL,
    TransactionDate DATETIME NOT NULL CONSTRAINT DF_InventoryTransactions_Date DEFAULT GETDATE(),
    Remarks VARCHAR(200) NULL,
    CONSTRAINT PK_Inventory_Transactions PRIMARY KEY (TransactionID),
    CONSTRAINT FK_InventoryTransactions_PartStock FOREIGN KEY (StockID) REFERENCES Part_Stock(StockID),
    CONSTRAINT FK_InventoryTransactions_ServiceJobs FOREIGN KEY (ServiceJobID) REFERENCES Service_Jobs(ServiceJobID),
    CONSTRAINT CK_InventoryTransactions_Type CHECK (TransactionType IN ('Procurement', 'Issue', 'Return', 'Adjustment')),
    CONSTRAINT CK_InventoryTransactions_Quantity CHECK (Quantity > 0)
);
GO

-- Approval_Requests: discounts, refunds, transfers and procurement that need approval
CREATE TABLE Approval_Requests (
    RequestID INT IDENTITY(1,1) NOT NULL,
    RequestType VARCHAR(20) NOT NULL,
    RequestedBy INT NOT NULL,
    BookingID INT NULL,
    VehicleID INT NULL,
    ToBranchID INT NULL,
    StockID INT NULL,
    Quantity INT NULL,
    Amount DECIMAL(12,2) NULL,
    Reason VARCHAR(300) NULL,
    RequestStatus VARCHAR(10) NOT NULL CONSTRAINT DF_ApprovalRequests_Status DEFAULT 'Pending',
    RequestDate DATETIME NOT NULL CONSTRAINT DF_ApprovalRequests_Date DEFAULT GETDATE(),
    CONSTRAINT PK_Approval_Requests PRIMARY KEY (RequestID),
    CONSTRAINT FK_ApprovalRequests_Users FOREIGN KEY (RequestedBy) REFERENCES Users(UserID),
    CONSTRAINT FK_ApprovalRequests_Bookings FOREIGN KEY (BookingID) REFERENCES Bookings(BookingID),
    CONSTRAINT FK_ApprovalRequests_Vehicles FOREIGN KEY (VehicleID) REFERENCES Vehicles(VehicleID),
    CONSTRAINT FK_ApprovalRequests_Branches FOREIGN KEY (ToBranchID) REFERENCES Branches(BranchID),
    CONSTRAINT FK_ApprovalRequests_PartStock FOREIGN KEY (StockID) REFERENCES Part_Stock(StockID),
    CONSTRAINT CK_ApprovalRequests_Type CHECK (RequestType IN ('Discount', 'Vehicle Transfer', 'Refund', 'Procurement')),
    CONSTRAINT CK_ApprovalRequests_Status CHECK (RequestStatus IN ('Pending', 'Approved', 'Rejected')),
    CONSTRAINT CK_ApprovalRequests_Quantity CHECK (Quantity > 0),
    CONSTRAINT CK_ApprovalRequests_Amount CHECK (Amount > 0),
    CONSTRAINT CK_ApprovalRequests_Details CHECK (
        (RequestType IN ('Discount', 'Refund') AND BookingID IS NOT NULL AND Amount IS NOT NULL)
        OR (RequestType = 'Vehicle Transfer' AND VehicleID IS NOT NULL AND ToBranchID IS NOT NULL)
        OR (RequestType = 'Procurement' AND ((StockID IS NOT NULL AND Quantity IS NOT NULL) OR Amount IS NOT NULL))
    )
);
GO

-- Approval_History: every action taken on an approval request
CREATE TABLE Approval_History (
    HistoryID INT IDENTITY(1,1) NOT NULL,
    RequestID INT NOT NULL,
    ActionBy INT NOT NULL,
    Action VARCHAR(10) NOT NULL,
    Remarks VARCHAR(300) NULL,
    ActionDate DATETIME NOT NULL CONSTRAINT DF_ApprovalHistory_Date DEFAULT GETDATE(),
    CONSTRAINT PK_Approval_History PRIMARY KEY (HistoryID),
    CONSTRAINT FK_ApprovalHistory_ApprovalRequests FOREIGN KEY (RequestID) REFERENCES Approval_Requests(RequestID) ON DELETE CASCADE,
    CONSTRAINT FK_ApprovalHistory_Users FOREIGN KEY (ActionBy) REFERENCES Users(UserID),
    CONSTRAINT CK_ApprovalHistory_Action CHECK (Action IN ('Submitted', 'Approved', 'Rejected'))
);
GO

-- Audit_Logs: change history written by the triggers
CREATE TABLE Audit_Logs (
    AuditID BIGINT IDENTITY(1,1) NOT NULL,
    UserID INT NULL,
    ActionType VARCHAR(10) NOT NULL,
    TableName VARCHAR(60) NOT NULL,
    RecordID INT NOT NULL,
    OldValues VARCHAR(MAX) NULL,
    NewValues VARCHAR(MAX) NULL,
    LogDate DATETIME NOT NULL CONSTRAINT DF_AuditLogs_LogDate DEFAULT GETDATE(),
    CONSTRAINT PK_Audit_Logs PRIMARY KEY (AuditID),
    CONSTRAINT FK_AuditLogs_Users FOREIGN KEY (UserID) REFERENCES Users(UserID),
    CONSTRAINT CK_AuditLogs_ActionType CHECK (ActionType IN ('INSERT', 'UPDATE', 'DELETE'))
);
GO

-- check: list all tables that were created
SELECT TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_NAME;
GO
