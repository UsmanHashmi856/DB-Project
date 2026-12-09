# Smart Car Showroom Management System
## Relational Schema (Microsoft SQL Server)

Database name: **SmartCarShowroomDB**

This document converts the Chen ERD into relational tables. Every table lists its attributes, SQL Server data types, primary key, foreign keys and the other constraints that will be written in the DDL script.

Notation used in the Key column:
- **PK** = primary key
- **FK** = foreign key
- **UQ** = unique constraint

All identity columns start at 1 and increase by 1. Text columns use `VARCHAR`, since all our data is plain English text. Money values use `DECIMAL(12,2)` so that amounts up to 9,999,999,999.99 PKR can be stored without rounding errors.

---

### 1. Roles

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| RoleID | INT IDENTITY(1,1) | PK | NOT NULL |
| RoleName | VARCHAR(30) | UQ | NOT NULL, CHECK in ('Administrator','Sales Consultant','Workshop Manager','Inventory Manager','Finance Officer') |
| Description | VARCHAR(150) | | NULL |

### 2. Branches

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| BranchID | INT IDENTITY(1,1) | PK | NOT NULL |
| BranchName | VARCHAR(80) | UQ | NOT NULL |
| City | VARCHAR(50) | | NOT NULL |
| Address | VARCHAR(200) | | NULL |
| Phone | VARCHAR(20) | | NULL |
| MonthlyBudget | DECIMAL(12,2) | | NOT NULL, DEFAULT 0, CHECK (MonthlyBudget >= 0) |
| IsActive | BIT | | NOT NULL, DEFAULT 1 |

### 3. Users

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| UserID | INT IDENTITY(1,1) | PK | NOT NULL |
| FullName | VARCHAR(100) | | NOT NULL |
| Username | VARCHAR(50) | UQ | NOT NULL |
| PasswordHash | VARCHAR(255) | | NOT NULL (bcrypt hash, never the plain password) |
| Email | VARCHAR(100) | UQ | NOT NULL |
| Phone | VARCHAR(20) | | NULL |
| RoleID | INT | FK → Roles(RoleID) | NOT NULL, ON DELETE NO ACTION |
| BranchID | INT | FK → Branches(BranchID) | NULL (the Administrator is not tied to one branch) |
| IsActive | BIT | | NOT NULL, DEFAULT 1 |
| CreatedAt | DATETIME | | NOT NULL, DEFAULT GETDATE() |

### 4. Sales_Consultants

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| ConsultantID | INT IDENTITY(1,1) | PK | NOT NULL |
| UserID | INT | FK → Users(UserID), UQ | NOT NULL (one consultant profile per user account) |
| Specialization | VARCHAR(30) | | NOT NULL, CHECK in ('New Cars','Used Cars','Commercial Vehicles','Car Financing') |
| ConsultantStatus | VARCHAR(15) | | NOT NULL, DEFAULT 'Available', CHECK in ('Available','Assigned','Busy','Completed') |
| DiscountLimit | DECIMAL(12,2) | | NOT NULL, DEFAULT 50000, CHECK (DiscountLimit >= 0) |
| HireDate | DATE | | NOT NULL, DEFAULT GETDATE() |

The consultant's branch is not repeated here. It is read from the related Users row, which avoids storing the same fact twice.

### 5. Customers

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| CustomerID | INT IDENTITY(1,1) | PK | NOT NULL |
| FullName | VARCHAR(100) | | NOT NULL |
| CNIC | VARCHAR(15) | UQ | NOT NULL, CHECK format 12345-1234567-1 (LIKE with digit patterns) |
| Phone | VARCHAR(20) | UQ | NOT NULL |
| Email | VARCHAR(100) | | NULL |
| Address | VARCHAR(200) | | NULL |
| City | VARCHAR(50) | | NULL |
| RegisteredAt | DATETIME | | NOT NULL, DEFAULT GETDATE() |

### 6. Car_Models

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| CarModelID | INT IDENTITY(1,1) | PK | NOT NULL |
| Make | VARCHAR(40) | | NOT NULL |
| ModelName | VARCHAR(40) | | NOT NULL |
| Variant | VARCHAR(40) | | NOT NULL |
| BodyType | VARCHAR(25) | | NULL, CHECK in ('Sedan','Hatchback','SUV','Crossover','Pickup','Van') |
| FuelType | VARCHAR(15) | | NULL, CHECK in ('Petrol','Diesel','Hybrid','Electric') |
| EngineCC | INT | | NULL, CHECK (EngineCC > 0) |

Unique constraint on (Make, ModelName, Variant) so the same variant is not entered twice.

### 7. Vehicles

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| VehicleID | INT IDENTITY(1,1) | PK | NOT NULL |
| CarModelID | INT | FK → Car_Models(CarModelID) | NOT NULL |
| BranchID | INT | FK → Branches(BranchID) | NOT NULL |
| VIN | VARCHAR(17) | UQ | NOT NULL (prevents duplicate chassis numbers) |
| Colour | VARCHAR(30) | | NOT NULL |
| ManufactureYear | INT | | NOT NULL, CHECK (ManufactureYear BETWEEN 1990 AND YEAR(GETDATE()) + 1) |
| Mileage | INT | | NOT NULL, DEFAULT 0, CHECK (Mileage >= 0) |
| PurchaseCost | DECIMAL(12,2) | | NOT NULL, CHECK (PurchaseCost > 0) |
| SellingPrice | DECIMAL(12,2) | | NOT NULL, CHECK (SellingPrice > 0) |
| VehicleCondition | VARCHAR(10) | | NOT NULL, CHECK in ('New','Used','Trade-In') |
| VehicleStatus | VARCHAR(12) | | NOT NULL, DEFAULT 'Available', CHECK in ('Available','Reserved','Sold','Delivered') |
| TradeInValue | DECIMAL(12,2) | | NULL, CHECK (TradeInValue >= 0) |
| StockInDate | DATE | | NOT NULL, DEFAULT GETDATE() |

### 8. Inquiries

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| InquiryID | INT IDENTITY(1,1) | PK | NOT NULL |
| CustomerID | INT | FK → Customers(CustomerID) | NOT NULL |
| BranchID | INT | FK → Branches(BranchID) | NOT NULL |
| CarModelID | INT | FK → Car_Models(CarModelID) | NULL (a service appointment has no model of interest) |
| ConsultantID | INT | FK → Sales_Consultants(ConsultantID) | NULL until a consultant is assigned |
| InquiryType | VARCHAR(20) | | NOT NULL, CHECK in ('Test Drive','Purchase','Trade-In','Service Appointment') |
| InquirySource | VARCHAR(15) | | NOT NULL, DEFAULT 'Walk-in', CHECK in ('Website','Mobile App','Call Centre','Walk-in') |
| Priority | VARCHAR(10) | | NOT NULL, DEFAULT 'Warm', CHECK in ('Hot','Warm','Cold') |
| InquiryStatus | VARCHAR(15) | | NOT NULL, DEFAULT 'New', CHECK in ('New','Contacted','Test Drive','Negotiation','Booked','Delivered','Lost') |
| InquiryDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |
| Notes | VARCHAR(300) | | NULL |

### 9. Consultant_Activities

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| ActivityID | INT IDENTITY(1,1) | PK | NOT NULL |
| ConsultantID | INT | FK → Sales_Consultants(ConsultantID) | NOT NULL |
| InquiryID | INT | FK → Inquiries(InquiryID) | NOT NULL |
| ActivityType | VARCHAR(25) | | NOT NULL, CHECK in ('Assigned','Call','Visit','Test Drive','Follow Up','Negotiation','Closed') |
| ActivityDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |
| Notes | VARCHAR(300) | | NULL |

This is the associative table that resolves the many-to-many relationship between consultants and inquiries.

### 10. Test_Drives

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| TestDriveID | INT IDENTITY(1,1) | PK | NOT NULL |
| InquiryID | INT | FK → Inquiries(InquiryID) | NOT NULL |
| VehicleID | INT | FK → Vehicles(VehicleID) | NOT NULL |
| ScheduledAt | DATETIME | | NOT NULL |
| TestDriveStatus | VARCHAR(12) | | NOT NULL, DEFAULT 'Scheduled', CHECK in ('Scheduled','Completed','Cancelled') |
| Feedback | VARCHAR(300) | | NULL |

### 11. Bookings

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| BookingID | INT IDENTITY(1,1) | PK | NOT NULL |
| InquiryID | INT | FK → Inquiries(InquiryID), UQ | NOT NULL (one inquiry becomes at most one booking) |
| VehicleID | INT | FK → Vehicles(VehicleID) | NOT NULL |
| BookingDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |
| SalePrice | DECIMAL(12,2) | | NOT NULL, CHECK (SalePrice > 0) |
| DiscountAmount | DECIMAL(12,2) | | NOT NULL, DEFAULT 0, CHECK (DiscountAmount >= 0 AND DiscountAmount < SalePrice) |
| BookingStatus | VARCHAR(12) | | NOT NULL, DEFAULT 'Confirmed', CHECK in ('Confirmed','Cancelled','Completed') |
| DeliveryDate | DATE | | NULL |

A filtered unique index on VehicleID where BookingStatus = 'Confirmed' makes sure the same car cannot have two live bookings. This is what stops the double-booking race condition at database level.

The customer and the consultant are not repeated here because they are already stored on the related inquiry.

### 12. Payments

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| PaymentID | INT IDENTITY(1,1) | PK | NOT NULL |
| BookingID | INT | FK → Bookings(BookingID) | NOT NULL |
| Amount | DECIMAL(12,2) | | NOT NULL, CHECK (Amount > 0) |
| PaymentType | VARCHAR(12) | | NOT NULL, CHECK in ('Advance','Remaining','Full','Refund') |
| PaymentMethod | VARCHAR(20) | | NOT NULL, CHECK in ('Cash','Bank Transfer','Bank Leasing','Installments') |
| BankName | VARCHAR(60) | | NULL |
| ReferenceNo | VARCHAR(40) | | NULL |
| PaymentDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |

### 13. Invoices

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| InvoiceID | INT IDENTITY(1,1) | PK | NOT NULL |
| PaymentID | INT | FK → Payments(PaymentID), UQ | NOT NULL (one invoice per payment) |
| InvoiceNumber | VARCHAR(25) | UQ | NOT NULL |
| InvoiceDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |

The invoice amount is not stored again because it is always the amount of the related payment.

### 14. Expenses

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| ExpenseID | INT IDENTITY(1,1) | PK | NOT NULL |
| BranchID | INT | FK → Branches(BranchID) | NOT NULL |
| Category | VARCHAR(25) | | NOT NULL, CHECK in ('Procurement','Transport','Commission','Workshop','Utilities','Other') |
| Amount | DECIMAL(12,2) | | NOT NULL, CHECK (Amount > 0) |
| ExpenseDate | DATE | | NOT NULL, DEFAULT GETDATE() |
| Description | VARCHAR(200) | | NULL |

### 15. Approval_Requests

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| RequestID | INT IDENTITY(1,1) | PK | NOT NULL |
| RequestType | VARCHAR(20) | | NOT NULL, CHECK in ('Discount','Vehicle Transfer','Refund','Procurement') |
| RequestedBy | INT | FK → Users(UserID) | NOT NULL |
| BookingID | INT | FK → Bookings(BookingID) | NULL (used by Discount and Refund requests) |
| VehicleID | INT | FK → Vehicles(VehicleID) | NULL (used by Vehicle Transfer requests) |
| ToBranchID | INT | FK → Branches(BranchID) | NULL (destination branch of a transfer) |
| StockID | INT | FK → Part_Stock(StockID) | NULL (used by Procurement requests) |
| Quantity | INT | | NULL, CHECK (Quantity > 0) |
| Amount | DECIMAL(12,2) | | NULL, CHECK (Amount > 0) |
| Reason | VARCHAR(300) | | NULL |
| RequestStatus | VARCHAR(10) | | NOT NULL, DEFAULT 'Pending', CHECK in ('Pending','Approved','Rejected') |
| RequestDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |

One table is used for all four request types because they share the same workflow. The optional foreign keys say which record the request is about, and a CHECK constraint makes sure the right one is filled for each RequestType.

### 16. Approval_History

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| HistoryID | INT IDENTITY(1,1) | PK | NOT NULL |
| RequestID | INT | FK → Approval_Requests(RequestID) | NOT NULL |
| ActionBy | INT | FK → Users(UserID) | NOT NULL |
| Action | VARCHAR(10) | | NOT NULL, CHECK in ('Submitted','Approved','Rejected') |
| Remarks | VARCHAR(300) | | NULL |
| ActionDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |

### 17. Parts

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| PartID | INT IDENTITY(1,1) | PK | NOT NULL |
| PartNumber | VARCHAR(30) | UQ | NOT NULL |
| PartName | VARCHAR(80) | | NOT NULL |
| Category | VARCHAR(15) | | NOT NULL, CHECK in ('Spare Part','Accessory') |
| UnitPrice | DECIMAL(10,2) | | NOT NULL, CHECK (UnitPrice > 0) |

### 18. Accessories

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| PartID | INT | PK, FK → Parts(PartID) | NOT NULL (the accessory is also a row in Parts) |
| AccessoryType | VARCHAR(20) | | NOT NULL, CHECK in ('Floor Mats','Alloy Rims','Dash Cam','Seat Covers','Other') |
| WarrantyMonths | INT | | NOT NULL, DEFAULT 0, CHECK (WarrantyMonths >= 0) |

Accessories is a sub-type of Parts (a one-to-one "is a" relationship). Details common to every part, such as name, price and stock, stay in Parts and Part_Stock, and only the accessory-specific details are kept here. Only parts with Category = 'Accessory' should have a row in this table, which will be checked by a trigger in Phase 4.

### 19. Part_Stock

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| StockID | INT IDENTITY(1,1) | PK | NOT NULL |
| PartID | INT | FK → Parts(PartID) | NOT NULL |
| BranchID | INT | FK → Branches(BranchID) | NOT NULL |
| Quantity | INT | | NOT NULL, DEFAULT 0, CHECK (Quantity >= 0) — this is what prevents negative stock |
| ReorderLevel | INT | | NOT NULL, DEFAULT 5, CHECK (ReorderLevel >= 0) |

Unique constraint on (PartID, BranchID): one stock row per part per branch. This table resolves the many-to-many relationship between parts and branches.

### 20. Inventory_Transactions

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| TransactionID | INT IDENTITY(1,1) | PK | NOT NULL |
| StockID | INT | FK → Part_Stock(StockID) | NOT NULL |
| ServiceJobID | INT | FK → Service_Jobs(ServiceJobID) | NULL (filled when parts are issued to a job) |
| TransactionType | VARCHAR(12) | | NOT NULL, CHECK in ('Procurement','Issue','Return','Adjustment') |
| Quantity | INT | | NOT NULL, CHECK (Quantity > 0) |
| TransactionDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |
| Remarks | VARCHAR(200) | | NULL |

### 21. Workshops

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| WorkshopID | INT IDENTITY(1,1) | PK | NOT NULL |
| BranchID | INT | FK → Branches(BranchID) | NOT NULL |
| WorkshopName | VARCHAR(80) | UQ | NOT NULL |
| BayCapacity | INT | | NOT NULL, CHECK (BayCapacity > 0) |
| Phone | VARCHAR(20) | | NULL |
| IsActive | BIT | | NOT NULL, DEFAULT 1 |

### 22. Service_Jobs

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| ServiceJobID | INT IDENTITY(1,1) | PK | NOT NULL |
| WorkshopID | INT | FK → Workshops(WorkshopID) | NULL until the job is assigned to a workshop |
| CustomerID | INT | FK → Customers(CustomerID) | NOT NULL |
| VehicleID | INT | FK → Vehicles(VehicleID) | NULL (only if the car was bought from us) |
| VehicleRegNo | VARCHAR(20) | | NULL (used when the car is not in our Vehicles table). CHECK: VehicleID or VehicleRegNo must be filled |
| JobDescription | VARCHAR(300) | | NOT NULL |
| JobPriority | VARCHAR(10) | | NOT NULL, DEFAULT 'Normal', CHECK in ('Normal','Urgent','Warranty') |
| JobStatus | VARCHAR(12) | | NOT NULL, DEFAULT 'Pending', CHECK in ('Pending','Assigned','In Progress','Completed','Cancelled') |
| ServiceCharge | DECIMAL(10,2) | | NOT NULL, DEFAULT 0, CHECK (ServiceCharge >= 0) |
| CreatedAt | DATETIME | | NOT NULL, DEFAULT GETDATE() |
| DueDate | DATE | | NULL (used to find overdue jobs) |
| CompletedAt | DATETIME | | NULL, CHECK (CompletedAt >= CreatedAt) |

### 23. Audit_Logs

| Column | Data type | Key | Constraints |
| --- | --- | --- | --- |
| AuditID | BIGINT IDENTITY(1,1) | PK | NOT NULL |
| UserID | INT | FK → Users(UserID) | NULL (a trigger may not always know the application user) |
| ActionType | VARCHAR(10) | | NOT NULL, CHECK in ('INSERT','UPDATE','DELETE') |
| TableName | VARCHAR(60) | | NOT NULL |
| RecordID | INT | | NOT NULL |
| OldValues | VARCHAR(MAX) | | NULL |
| NewValues | VARCHAR(MAX) | | NULL |
| LogDate | DATETIME | | NOT NULL, DEFAULT GETDATE() |

Normal application users will only be granted SELECT on this table, so audit records cannot be changed or deleted by them.

---

## Foreign key summary

| Child table | Column | Parent table | Delete rule |
| --- | --- | --- | --- |
| Users | RoleID | Roles | NO ACTION |
| Users | BranchID | Branches | NO ACTION |
| Sales_Consultants | UserID | Users | CASCADE |
| Vehicles | CarModelID | Car_Models | NO ACTION |
| Vehicles | BranchID | Branches | NO ACTION |
| Inquiries | CustomerID | Customers | NO ACTION |
| Inquiries | BranchID | Branches | NO ACTION |
| Inquiries | CarModelID | Car_Models | NO ACTION |
| Inquiries | ConsultantID | Sales_Consultants | SET NULL |
| Consultant_Activities | ConsultantID | Sales_Consultants | NO ACTION |
| Consultant_Activities | InquiryID | Inquiries | CASCADE |
| Test_Drives | InquiryID | Inquiries | CASCADE |
| Test_Drives | VehicleID | Vehicles | NO ACTION |
| Bookings | InquiryID | Inquiries | NO ACTION |
| Bookings | VehicleID | Vehicles | NO ACTION |
| Payments | BookingID | Bookings | NO ACTION |
| Invoices | PaymentID | Payments | NO ACTION |
| Expenses | BranchID | Branches | NO ACTION |
| Approval_Requests | RequestedBy | Users | NO ACTION |
| Approval_Requests | BookingID / VehicleID / ToBranchID / StockID | Bookings / Vehicles / Branches / Part_Stock | NO ACTION |
| Approval_History | RequestID | Approval_Requests | CASCADE |
| Approval_History | ActionBy | Users | NO ACTION |
| Accessories | PartID | Parts | CASCADE |
| Part_Stock | PartID | Parts | NO ACTION |
| Part_Stock | BranchID | Branches | NO ACTION |
| Inventory_Transactions | StockID | Part_Stock | NO ACTION |
| Inventory_Transactions | ServiceJobID | Service_Jobs | NO ACTION |
| Workshops | BranchID | Branches | NO ACTION |
| Service_Jobs | WorkshopID | Workshops | NO ACTION |
| Service_Jobs | CustomerID | Customers | NO ACTION |
| Service_Jobs | VehicleID | Vehicles | NO ACTION |
| Audit_Logs | UserID | Users | NO ACTION |

Most foreign keys use NO ACTION so that history is never silently deleted. CASCADE is only used where the child row has no meaning without its parent.

## Planned indexes (created in Phase 4)

| Index | Table and columns | Why |
| --- | --- | --- |
| IX_Vehicles_Branch_Status | Vehicles(BranchID, VehicleStatus) | The most common stock lookup |
| IX_Vehicles_Model_Branch_Status | Vehicles(CarModelID, BranchID, VehicleStatus) | Searching stock by model in a branch |
| IX_Inquiries_Status | Inquiries(InquiryStatus) | Lead lists and the status report |
| IX_Inquiries_Consultant | Inquiries(ConsultantID) | A consultant's own leads |
| IX_Customers_Phone | Customers(Phone) | Searching a customer by phone |
| IX_Payments_Date | Payments(PaymentDate) | Financial reports by date range |
| IX_ServiceJobs_Status | Service_Jobs(JobStatus, JobPriority) | Workshop job lists |

Every primary key is a clustered index by default. The indexes above are nonclustered.
