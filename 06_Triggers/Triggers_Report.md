# Trigger Implementation Report

**Smart Car Showroom Management System** · Microsoft SQL Server 2022

Files: `triggers.sql` (9 triggers), `triggers_test.sql` (13 test cases). The real output of the tests is in `triggers_test_output.txt`. Every test ends with ROLLBACK, so the tests can be run again and again.

## 1. Design rules we followed

- **Set-based.** SQL Server fires a trigger once per statement, not once per row. So every trigger joins the `inserted` and `deleted` tables, and never reads one row into a variable. Test 08 inserts three inventory rows in one statement, and all three are handled.
- **No duplicate logic.** The procedures lock the rows and validate input. The triggers do the automatic follow-up work, such as status changes, stock changes and audit rows, so it happens the same way from the app, from SSMS or from any other script.
- **No recursion.** Triggers only update other tables, and `RECURSIVE_TRIGGERS` is OFF (the default). For example, the booking trigger updates Vehicles, which fires the vehicle audit trigger, which only inserts into Audit_Logs.
- **Errors.** A broken business rule is reported with `THROW 50xxx, 'Error: ...', 1;`, as in our Lab 10. This rolls back the whole statement.
- **Who did it.** After login, the app runs `sp_set_session_context 'UserID'`, and the triggers read `SESSION_CONTEXT(N'UserID')` for the audit rows.

## 2. The triggers

| # | Trigger | Event | Purpose (rubric item) |
|---|---|---|---|
| 1 | trg_Bookings_AfterInsert | AFTER INSERT on Bookings | blocks sale of a reserved/sold car; car Available → Reserved, inquiry → Booked; audit |
| 2 | trg_Bookings_AfterUpdate | AFTER UPDATE on Bookings | Cancelled → car Available again; Completed → car Delivered; closed bookings cannot reopen; audit |
| 3 | trg_Payments_AfterInsert | AFTER INSERT on Payments | audit log of every financial transaction; no over-payment; fully paid → car Sold |
| 4 | trg_Payments_BlockChanges | INSTEAD OF UPDATE, DELETE on Payments | payments are never edited or deleted (refund instead) |
| 5 | trg_InventoryTransactions_AfterInsert | AFTER INSERT on Inventory_Transactions | stock update on procurement / issue / return; **no negative parts stock** |
| 6 | trg_Inquiries_ConsultantChange | AFTER INSERT, UPDATE on Inquiries | consultant assignment history + consultant status change |
| 7 | trg_Vehicles_AfterUpdate | AFTER UPDATE on Vehicles | audits status, branch (stock transfer) and price changes |
| 8 | trg_ApprovalRequests_Audit | AFTER UPDATE on Approval_Requests | audits every approval decision |
| 9 | trg_AuditLogs_BlockChanges | INSTEAD OF UPDATE, DELETE on Audit_Logs | audit records cannot be changed or removed |

## 3. Use cases with before / after output

**Test 01: a booking reserves the car (trigger 1).**

```
Before  VehicleID 1  Available        Before  InquiryID 26  New
After   VehicleID 1  Reserved         After   InquiryID 26  Booked
Audit   Bookings INSERT 15  VehicleID=1; SalePrice=6900000.00; Discount=0.00; Status=Confirmed
```

**Test 02: no sale of a delivered car (trigger 1).** Expected and actual result:

```
Blocked 50001 Error: this vehicle is already reserved, sold or delivered.
```

For a Reserved car, the unique index `UX_Bookings_ActiveVehicle` stops the second booking even before the trigger runs, so the data is protected at two levels.

**Test 03: cancel and complete (trigger 2).**

```
Before  Booking 7  Confirmed  Sold       Booked      |  Booking 9  Confirmed  Reserved   Booked
After   Booking 7  Completed  Delivered  Delivered   |  Booking 9  Cancelled  Available  Lost
```

**Test 04:** reopening completed booking 1 gives `50002 Error: a completed or cancelled booking cannot be changed.`

**Test 05: payment audit and Reserved → Sold (trigger 3).**

```
Before  Booking 12  Vehicle 18  Reserved
After   Booking 12  Vehicle 18  Sold
Audit   Payments INSERT 23  UserID 1  BookingID=12; Amount=4480000.00; Type=Remaining; Method=Bank Transfer
```

**Test 06:** paying 9,999,999 on booking 9 gives `50003 Error: payment is more than the remaining balance of the booking.`

**Test 07 (trigger 4):** DELETE and UPDATE on Payments both give `50004`, and payment 1 still shows 2,300,000.

**Test 08: stock update with many rows in one statement (trigger 5).** Procurement 10 and Issue 2 on stock 1, and Adjustment 1 on stock 2:

```
Before  Stock 1 = 40   Stock 2 = 6
After   Stock 1 = 48   Stock 2 = 5
```

**Test 09: no negative stock (trigger 5).** Issuing 500 parts gives `50005 Error: not enough parts in stock for this issue.` Stock 1 stays at 40.

**Test 10: consultant assignment history and status (trigger 6).** A new lead is given to Bilal (consultant 3), and an 'Assigned' history row is written automatically. After one more lead is moved to him, he has 4 active leads and becomes Busy:

```
Before  3 Assigned   4 Assigned
History 3  InquiryID 38  Assigned  Lead assigned to consultant
After   3 Busy       4 Assigned
```

**Test 11: transfer audit (trigger 7).**

```
Vehicles UPDATE 3  Status=Available; BranchID=1; ...  ->  Status=Available; BranchID=3; ...
```

**Test 12 (trigger 8):** rejecting request 8 is logged as `Status=Pending; Amount=120000.00 -> Status=Rejected; Amount=120000.00`.

**Test 13 (trigger 9):** `DELETE FROM Audit_Logs` and `UPDATE Audit_Logs` both give `50009 Error: audit records cannot be changed or deleted.`

## 4. Audit logging

Audit_Logs stores the AuditID, UserID (from the application context), ActionType, TableName, RecordID, OldValues, NewValues and LogDate. Rows are added only by the triggers. Audit records are protected twice:

1. Trigger 9 blocks UPDATE and DELETE for everyone, even dbo.
2. `rbac.sql` gives DENY INSERT, UPDATE, DELETE on Audit_Logs to all five application roles. Only Admin_Role may SELECT.

The triggers can still write audit rows, because the trigger and the table have the same owner (dbo). This is called ownership chaining.

## 5. How to run it in SSMS

1. Run `ddl.sql`, `dml.sql` and then `triggers.sql`. Run the triggers after the DML, so the demo data is not processed twice.
2. Run `triggers_test.sql` and compare each Before/After grid with the expected result written above each test.
