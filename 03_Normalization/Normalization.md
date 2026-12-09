# Smart Car Showroom Management System
## Normalization Report (1NF → 2NF → 3NF, with BCNF check)

This report explains how the database was normalized. It first explains the basic ideas, then shows a full worked example of converting one unnormalized showroom table into 3NF, and finally checks the real tables of our design.

---

## 1. Basic concepts used in this report

**Functional dependency (FD).** An attribute B is functionally dependent on A (written A → B) if every value of A always gives exactly one value of B. For example, VIN → Colour, because one chassis number belongs to one car which has one colour.

**Candidate key.** A minimal set of attributes that can identify a row uniquely. For example, in Vehicles both VehicleID and VIN are candidate keys.

**Primary key.** The candidate key we choose to use. We use surrogate INT IDENTITY keys (VehicleID, CustomerID and so on) because they are small, never change and make joins simple.

**Foreign key.** A column in one table that points to the primary key of another table, which keeps referential integrity.

**Partial dependency.** A non-key attribute depending on only part of a composite primary key. This breaks 2NF.

**Transitive dependency.** A non-key attribute depending on another non-key attribute. This breaks 3NF.

### Anomalies that normalization removes

| Anomaly | What it means | Example in an unnormalized showroom table |
| --- | --- | --- |
| Data redundancy | The same fact stored many times | The branch address is repeated in every vehicle row of that branch |
| Insertion anomaly | A new fact cannot be stored without unrelated data | A new car model cannot be added before any physical car of that model arrives |
| Update anomaly | One change must be made in many rows | Changing a customer's phone number requires updating every inquiry row |
| Deletion anomaly | Deleting a row loses unrelated facts | Deleting the last car of a branch also deletes that branch's address and phone |

---

## 2. Worked example: from unnormalized to 3NF

Showrooms often keep one big sheet like the one below. We use it as the starting point.

### 2.1 Unnormalized form (UNF)

| Booking ID | Customer Name | Customer Phone | Branch Name | Branch City | VIN | Make | Model | Variant | Sale Price | Payments (amount / date / method) |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Ali Raza | 0300-1234567 | City Motors Lahore | Lahore | VIN001 | Toyota | Corolla | Altis 1.6 | 6,200,000 | 500,000 / 2026-10-02 / Cash, 5,700,000 / 2026-10-20 / Bank Transfer |
| 2 | Sara Khan | 0321-7654321 | City Motors Lahore | Lahore | VIN002 | Honda | Civic | Oriel 1.8 | 8,100,000 | 800,000 / 2026-10-05 / Cash |

Problems: the Payments column holds several values in one cell (repeating group), and branch and customer details repeat on every row.

### 2.2 First Normal Form (1NF)

**Rule:** every cell holds a single atomic value and there are no repeating groups.

We split the repeating payments into separate rows. The key becomes the composite key (BookingID, PaymentDate).

| Booking ID | Payment Date | Customer Name | Customer Phone | Branch Name | Branch City | VIN | Make | Model | Variant | Sale Price | Payment Amount | Payment Method |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 2026-10-02 | Ali Raza | 0300-1234567 | City Motors Lahore | Lahore | VIN001 | Toyota | Corolla | Altis 1.6 | 6,200,000 | 500,000 | Cash |
| 1 | 2026-10-20 | Ali Raza | 0300-1234567 | City Motors Lahore | Lahore | VIN001 | Toyota | Corolla | Altis 1.6 | 6,200,000 | 5,700,000 | Bank Transfer |
| 2 | 2026-10-05 | Sara Khan | 0321-7654321 | City Motors Lahore | Lahore | VIN002 | Honda | Civic | Oriel 1.8 | 8,100,000 | 800,000 | Cash |

The table is now in 1NF, but the booking and car details are repeated for every payment.

### 2.3 Second Normal Form (2NF)

**Rule:** the table is in 1NF and no non-key attribute depends on only part of the composite key.

Functional dependencies in the 1NF table:

- BookingID → CustomerName, CustomerPhone, BranchName, BranchCity, VIN, Make, Model, Variant, SalePrice
- (BookingID, PaymentDate) → PaymentAmount, PaymentMethod

Everything except the payment columns depends on BookingID alone, which is only part of the key. These are partial dependencies, so we split the table.

**Booking (BookingID is the key)**

| Booking ID | Customer Name | Customer Phone | Branch Name | Branch City | VIN | Make | Model | Variant | Sale Price |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | Ali Raza | 0300-1234567 | City Motors Lahore | Lahore | VIN001 | Toyota | Corolla | Altis 1.6 | 6,200,000 |
| 2 | Sara Khan | 0321-7654321 | City Motors Lahore | Lahore | VIN002 | Honda | Civic | Oriel 1.8 | 8,100,000 |

**Payment (BookingID + PaymentDate is the key)**

| Booking ID | Payment Date | Payment Amount | Payment Method |
| --- | --- | --- | --- |
| 1 | 2026-10-02 | 500,000 | Cash |
| 1 | 2026-10-20 | 5,700,000 | Bank Transfer |
| 2 | 2026-10-05 | 800,000 | Cash |

Both tables are now in 2NF.

### 2.4 Third Normal Form (3NF)

**Rule:** the table is in 2NF and no non-key attribute depends on another non-key attribute (no transitive dependency).

In the Booking table there are still transitive dependencies:

- BookingID → VIN and VIN → Make, Model, Variant, so the car details depend on VIN, not directly on BookingID.
- BookingID → BranchName and BranchName → BranchCity.
- BookingID → CustomerPhone, and CustomerPhone identifies the customer, so CustomerName depends on the customer, not on the booking.

We remove these into their own tables:

**Customers:** CustomerID (PK), FullName, Phone
**Branches:** BranchID (PK), BranchName, City
**Car_Models:** CarModelID (PK), Make, ModelName, Variant
**Vehicles:** VehicleID (PK), VIN (unique), CarModelID (FK), BranchID (FK)
**Bookings:** BookingID (PK), CustomerID (FK), VehicleID (FK), SalePrice
**Payments:** PaymentID (PK), BookingID (FK), Amount, PaymentDate, PaymentMethod

Now every non-key attribute depends on the key, the whole key and nothing but the key. All anomalies from section 1 are gone:

- The branch address is stored once in Branches, so there is no redundancy.
- A new car model can be added to Car_Models before any car arrives, so there is no insertion anomaly.
- A customer's phone number is changed in one place, so there is no update anomaly.
- Deleting a booking does not delete the branch or the customer, so there is no deletion anomaly.

### 2.5 BCNF check on the example

**Rule:** for every functional dependency X → Y, X must be a superkey.

In each of the six tables above, the only determinants are the primary keys and the unique columns (VIN in Vehicles, Phone in Customers), and a unique column is a candidate key. So every determinant is a superkey and all tables are already in BCNF.

---

## 3. Normalization check of the actual database

The same reasoning was applied to the whole design. The table below records the result for each table and the dependency that was removed.

| Table | Candidate keys | Highest normal form | Note |
| --- | --- | --- | --- |
| Roles | RoleID, RoleName | BCNF | Only two attributes besides the key |
| Branches | BranchID, BranchName | BCNF | City depends on the branch itself, not on another attribute |
| Users | UserID, Username, Email | BCNF | RoleName is not stored here, only RoleID, so there is no transitive dependency |
| Sales_Consultants | ConsultantID, UserID | BCNF | The branch is read from Users instead of being repeated |
| Customers | CustomerID, CNIC, Phone | BCNF | Three candidate keys, all are superkeys |
| Car_Models | CarModelID, (Make, ModelName, Variant) | BCNF | Separating this from Vehicles removed the repetition of make and model |
| Vehicles | VehicleID, VIN | BCNF | Make and model are not stored here; only CarModelID is |
| Inquiries | InquiryID | BCNF | Customer name, branch name and model name are all referenced by ID only |
| Consultant_Activities | ActivityID, (ConsultantID, InquiryID, ActivityDate) | 3NF | Associative table for the consultant–inquiry many-to-many relationship |
| Test_Drives | TestDriveID | 3NF | Vehicle details come from Vehicles |
| Bookings | BookingID, InquiryID | BCNF | Customer and consultant are not repeated; they come through the inquiry |
| Payments | PaymentID | BCNF | Booking details are referenced, not copied |
| Invoices | InvoiceID, PaymentID, InvoiceNumber | BCNF | The amount is not stored again; it comes from the payment |
| Expenses | ExpenseID | BCNF | Branch name is not repeated |
| Approval_Requests | RequestID | BCNF | Requester name comes from Users |
| Approval_History | HistoryID | 3NF | Keeps one row per decision, so the request table stores no history |
| Parts | PartID, PartNumber | BCNF | UnitPrice belongs to the part itself |
| Accessories | PartID | BCNF | Sub-type of Parts; only accessory details are stored, so nothing is repeated |
| Part_Stock | StockID, (PartID, BranchID) | BCNF | Splitting stock from Parts removed the part name repeating per branch |
| Inventory_Transactions | TransactionID | 3NF | Quantity on hand is kept in Part_Stock, not recalculated here |
| Workshops | WorkshopID, WorkshopName | BCNF | Branch city is not repeated here |
| Service_Jobs | ServiceJobID | BCNF | Customer and vehicle are referenced by ID |
| Audit_Logs | AuditID | 3NF | A log table; old and new values are stored as text on purpose |

### Important dependencies that were removed during design

1. **VIN → Make, Model, Variant.** Solved by the separate Car_Models table. Without it, every car of the same model would repeat the make and model text.
2. **(PartID, BranchID) → PartName, UnitPrice.** Solved by splitting Parts (what the part is) from Part_Stock (how many are in each branch).
3. **UserID → Specialization, ConsultantStatus.** These only apply to consultants, so they were moved to Sales_Consultants instead of leaving NULLs in Users for every other role.
4. **BookingID → CustomerID through InquiryID.** The customer is stored once on the inquiry, and the booking points to the inquiry.
5. **PaymentID → Amount in Invoices.** The invoice does not store the amount again; the report query reads it from Payments.

### One deliberate exception

`Audit_Logs.OldValues` and `NewValues` hold several column values inside one text field, which is not atomic in the strict 1NF sense. This is a normal and accepted design for an audit table, because the log has to work for every table in the database and must keep a snapshot of the row as it was. It is a log of history, not operational data that we query by column.

---

## 4. Conclusion

All operational tables are in Third Normal Form, and most of them are also in Boyce-Codd Normal Form. We did not denormalize anything for speed; performance will be handled with indexes in Phase 4 instead, which keeps the data correct and still fast.
