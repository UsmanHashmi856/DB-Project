# Design Rationale

**Smart Car Showroom Management System** · Microsoft SQL Server 2022 + Python / Streamlit

This document explains why we designed the system the way we did. The details of each part are in the other folders (ERD, schema, normalization, SQL scripts and the four technical reports).

## 1. Scope and main workflow

The system follows one customer journey across five branches:

**Customer registration → inquiry → consultant assignment → test drive → negotiation → booking → payment → invoice → delivery → after-sales service.**

Every step is a row in a table, and every change of state (car Reserved, inquiry Booked, consultant Busy, stock reduced) is done by a stored procedure or a trigger. This way the same rules apply whether the change comes from the Streamlit app or from SSMS.

## 2. Entities and relationships

We have **23 tables**. The 20 suggested entities are used, plus three that we needed:

| Extra table | Why we added it |
|---|---|
| Sales_Consultants | Not every user is a consultant. Specialization, availability status and discount limit only belong to consultants, so they are in a 1:1 table linked to Users instead of many NULL columns in Users. |
| Part_Stock | The same part (e.g. an oil filter) is kept in several branches with a different quantity and reorder level. Quantity depends on (Part, Branch), not on the part alone, so a separate table is needed for 3NF. |
| Accessories | The rubric lists Accessory as an entity. An accessory is a part with extra attributes (type, warranty), so it is a sub-type of Parts that shares the PartID (1:1). |

Important design choices:

- **Inquiries is the centre of the sales side.** A booking always comes from an inquiry, so we can follow a sale back to the lead, the consultant and the source (walk-in, website, ...). This also gives the lead response and conversion reports.
- **A car is one row in Vehicles**, identified by its VIN (UNIQUE). Make, model and variant are in Car_Models, so they are not repeated for every car.
- **Payments are never edited.** A refund is a new payment row of type Refund. This keeps a full money trail, which is needed for audit.
- **Invoices are separate from Payments** (1:1). Each payment gets its own invoice number, and a missing invoice can be found easily.
- **Approval_Requests + Approval_History.** The request holds the current status; the history holds every action (Submitted, Approved, Rejected) with who did it and when. One request table serves all four types (discount, transfer, refund, procurement), with a CHECK constraint that makes sure each type has the columns it needs.
- **Service_Jobs.VehicleID is optional.** The workshop also repairs cars that were not sold by us, so it can store a registration number instead. A CHECK makes sure at least one of them is given.

## 3. Normalization

All tables are in 3NF (most are in BCNF). Repeating groups were removed (1NF), attributes that depend on part of a key moved out (2NF, e.g. part details out of Part_Stock), and transitive dependencies moved out (3NF, e.g. make/model out of Vehicles, branch city out of Users). Derived values such as the booking balance, days in stock and consultant workload are **not stored**; they are calculated by `fn_BookingBalance` and the views, so they can never be out of date. The only stored status that could be calculated is ConsultantStatus; we keep it because the assignment procedure needs it quickly, and the trigger updates it in the same transaction, so it stays correct.

## 4. Data types and constraints

- `VARCHAR` for text, `DECIMAL(12,2)` for money (never FLOAT, which has rounding errors), `DATE` / `DATETIME` with `GETDATE()` defaults, `BIT` for flags and `INT IDENTITY` keys (`BIGINT` for Audit_Logs, which grows fastest).
- Business rules that only need one row are CHECK constraints (statuses, positive amounts, CNIC format, `DiscountAmount < SalePrice`). Rules that need other rows are in procedures and triggers.
- A **filtered unique index** `UX_Bookings_ActiveVehicle (VehicleID) WHERE BookingStatus = 'Confirmed'` makes double booking impossible even if some code forgets the lock.

## 5. Transaction approach

Every operation that touches more than one table is one stored procedure with `SET XACT_ABORT ON`, `BEGIN TRY / BEGIN TRANSACTION / COMMIT`, and a CATCH block that checks `XACT_STATE()` and rolls back. We used **READ COMMITTED** (the default) and lock only the row that matters with `UPDLOCK, HOLDLOCK, ROWLOCK`. A whole SERIALIZABLE transaction would block other users for no reason; locking one car row gives the same safety where it is needed. The two-window test showed the second booking waiting about 7 seconds and then getting "not available", and the Python concurrency test (T35) showed exactly one of two parallel bookings succeeding.

In Python, procedures run with autocommit on (the procedure controls the transaction). When the Python code itself needs several statements together (for example a user and its consultant profile), the `transaction()` helper commits them together or rolls them all back (test T34).

## 6. RBAC strategy

Security is in two layers, as the brief asks:

1. **Database level.** Five database roles (Admin_Role, Sales_Role, Workshop_Role, Inventory_Role, Finance_Role) plus Login_Role. Each has its own SQL login, so the app connects as the role of the user who logged in. We followed least privilege: each role gets only the tables, views and procedures it needs, and DENY is used for sensitive data. For example the sales role cannot read the Vehicles table or Vehicle_Profit_View, so it can never see purchase cost or margin; it sees cars through Available_Vehicles_View and Vehicle_Basic_View. Nobody (not even Admin_Role) can change Audit_Logs. The login screen uses a login that can only run `sp_GetLoginUser`.
2. **Application level.** The sidebar shows only the pages of the user's role, every page is wrapped in a `guard()` check (typing another page's URL shows "Unauthorized"), and every service function that changes data starts with `require_role()`. Sales consultants only see their own leads, and workshop / inventory managers work with their own branch.

Passwords are stored as **bcrypt** hashes. All SQL in Python uses `?` parameters, so user input is never part of the SQL text.

Write operations that need many tables go through procedures with EXECUTE permission. Because the procedure and the tables have the same owner (dbo), SQL Server's ownership chaining lets the procedure do its work even though the role has no direct UPDATE right on those tables.

## 7. Triggers

Triggers do the automatic follow-up work that must always happen: reserve the car when a booking is inserted, mark it Sold when it is fully paid and Delivered on completion, change parts stock from inventory transactions (and refuse negative stock), keep the consultant history and status, and write audit rows. All nine triggers are **set-based** (they join `inserted` / `deleted`), because SQL Server fires a trigger once per statement, not once per row. We did not put the same rule in both a procedure and a trigger: procedures validate and lock, triggers react.

## 8. Views

Views are used for three reasons: to hide sensitive columns (Available_Vehicles_View and Vehicle_Basic_View have no cost), to write the long joins once for reports (Sales_Report_View, Finance_Summary_View, Workshop_Job_View, Branch_Inventory_View, Approval_Workflow_View), and to give each role exactly what it needs. Our latency test showed the same logical reads and plans for a view and the equivalent direct query, because a normal view stores no data. Views help security and simplicity, not speed.

## 9. Indexing and the read / write trade-off

A showroom system reads much more than it writes: consultants search cars and leads all day, but only a few bookings and payments are written per hour. So we added seven nonclustered indexes for the searches the app really runs (branch + status, model + branch + status, consultant + inquiry status, inquiry status, payment date, payment booking, inventory transaction date). On 100,000 inquiries and 50,000 cars they cut logical reads by up to 29 times. The cost is on writes: with four extra indexes the same 100,036-row insert took about 8 times longer and needed about 61 % more pages. That is why we did **not** add indexes on columns that already have a UNIQUE index (VIN, phone, CNIC), on small lookup tables, or a separate BranchID index when a composite index already starts with BranchID.

## 10. Frontend

Streamlit was used for the whole frontend, with a dark theme, KPI cards, plotly charts and simple forms. Each page file in `modules/` only draws the screen; all SQL is in `services/`, which keeps the pages short and lets the pytest tests call the same functions. The parts page refreshes its stock alerts every 15 seconds (`st.fragment`), which gives near real-time stock updates without reloading the page.

## 11. Limitations

- Payments are recorded transactions only; there is no real bank gateway (as the brief requires).
- Workshop scheduling is simple: a job is assigned to a workshop if it has a free service bay.
- The demo SQL logins use fixed passwords in `.env.example`; on a real server they would be changed and kept secret.
