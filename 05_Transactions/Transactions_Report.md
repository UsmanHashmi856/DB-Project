# Transaction Handling Report

**Smart Car Showroom Management System** · Microsoft SQL Server 2022

Files: `transactions.sql` (stored procedures), `transactions_demo.sql` (demonstration), `concurrency_session1.sql` and `concurrency_session2.sql` (two-window test). The real outputs are in `transactions_test_output.txt` and `concurrency_test_output.txt`.

## 1. How our transactions are written

Every business operation that touches more than one table is a stored procedure with the same structure:

```sql
SET XACT_ABORT ON;              -- any run-time error dooms the transaction
BEGIN TRY
    BEGIN TRANSACTION;
    -- 1. lock and check the rows we depend on (UPDLOCK, HOLDLOCK, ROWLOCK)
    -- 2. validate the business rules (THROW 50xxx if something is wrong)
    -- 3. do all inserts / updates
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0        -- 1 = still open, -1 = doomed, 0 = nothing open
        ROLLBACK TRANSACTION;   -- undo everything
    THROW;                      -- give the error to the caller (the Streamlit app)
END CATCH
```

| Procedure | What it does in one transaction |
|---|---|
| sp_CreateBooking | lock car, check inquiry and discount limit, insert booking (trigger reserves the car), optional advance payment + invoice |
| sp_RecordPayment | lock booking, check balance, insert payment (trigger audits it and marks the car Sold when fully paid), create invoice |
| sp_AssignConsultant | pick the least busy consultant of the branch (or check the chosen one), assign the lead (trigger writes the history and updates availability) |
| sp_SubmitApproval | check the request (booking, car, stock row, no duplicate pending request) and insert it with its 'Submitted' history row |
| sp_ProcessApproval | decide a discount / transfer / refund / procurement request and apply the result |
| sp_IssueParts | lock the stock row, check quantity and branch, issue parts (trigger reduces stock) |
| sp_CompleteServiceJob | close a service job with its charge |
| sp_DeliverVehicle | deliver only a fully paid booking (trigger marks car and inquiry Delivered) |

`fn_BookingBalance(@p_BookingID)` returns the amount still to pay (net price minus payments plus refunds). The Streamlit app calls all eight procedures with parameterized pyodbc calls (`services/booking_service.py`, `payment_service.py`, `approval_service.py`, `workshop_service.py`).

**Isolation level used:** READ COMMITTED (the SQL Server default) for all procedures. A whole SERIALIZABLE transaction would block many users. Instead, only the critical row is locked with `UPDLOCK, HOLDLOCK, ROWLOCK`, which gives the same protection for that row.

## 2. The three required scenarios

### Scenario 1: booking a vehicle and reserving stock

**COMMIT case.** Inquiry 26 books car 1 with a 25,000 discount and a 1,000,000 advance.

```
Before  1  Available
After   NewBookingID 17
After   1  Reserved            <- set by trigger trg_Bookings_AfterInsert
After   26 Booked
After   PaymentID 25  1000000.00  Advance  INV-2026-0025
```

**ROLLBACK case (failure half way).** Inquiry 27 books car 13 with the payment method 'Cheque', which the CHECK constraint does not allow. By the time the payment fails, the booking row has already been inserted. Because of XACT_ABORT and the CATCH block, the booking is rolled back too, so the car stays Available.

```
Before  13 Available
Rolled back  547  The INSERT statement conflicted with the CHECK constraint "CK_Payments_Method" ...
After   13 Available
After   BookingsForInquiry27 = 0
```

A second booking of car 1 gives `50102 Error: this vehicle is not available any more`.

### Scenario 2: assigning a consultant and updating availability

**COMMIT case.** Inquiry 27 (Islamabad) had no consultant. The procedure picked Bilal Ahmed, who had the fewest active leads. The trigger wrote an 'Assigned' row in Consultant_Activities and recalculated his status (0 leads = Available, 1 to 3 = Assigned, 4 or more = Busy).

**ROLLBACK case.** Inquiry 29 is in Rawalpindi, where the only consultant is Busy, so the result is `50303 Error: no consultant is available in this branch right now`. The inquiry is unchanged (ConsultantID NULL, status New).

### Scenario 3: recording a payment and generating an invoice

**COMMIT case.** Booking 12 owed 4,480,000. After the payment:

```
Before  Balance 4480000.00  VehicleStatus Reserved
After   INV-2026-0027  Balance .00  VehicleStatus Sold
Audit   UserID 14  Payments  BookingID=12; Amount=4480000.00; Type=Remaining; Method=Bank Transfer
```

**ROLLBACK cases.**

- Paying more than the balance gives `50204`.
- Scenario 3(c) writes the same steps by hand. The payment insert works, but the invoice uses a duplicate invoice number. In the CATCH block `XACT_STATE()` returned **-1** (a doomed transaction), so we rolled back. The count of payments for booking 9 was 1 before and still 1 after.

## 3. SAVE TRANSACTION (savepoint)

A consultant schedules a test drive, then adds two wrong activity rows by mistake. `ROLLBACK TRANSACTION beforeActivities` removes only the two wrong rows. The test drive and the correct activity are committed. This is the same method as in our Lab 11.

## 4. ACID in our system

| Property | Where we can see it |
|---|---|
| **Atomicity** | Scenario 1(b): the booking and the payment are saved together or not at all. |
| **Consistency** | CHECK, UNIQUE and FOREIGN KEY constraints, plus the rules in procedures and triggers (no double booking, no negative stock, no over-payment), keep the data valid after every transaction. |
| **Isolation** | UPDLOCK + HOLDLOCK on the car row makes the second booking wait until the first one finishes (section 5). |
| **Durability** | After COMMIT the change is written to the transaction log, so it survives a restart. SQL Server recovers committed work from the log. |

## 5. Concurrency: two customers booking the same car

**Part A, the safe way.** These were run as two real sessions at the same time:

```
Window 1 (started 12:20:32)  locks car 3, waits 10 s, books it  -> BookingID 19 for inquiry 16
Window 2 (started 12:20:35)  EXEC sp_CreateBooking for car 3 (inquiry 21)
                             ... waits for window 1 ...
                             finished 12:20:42: 50102 Error: this vehicle is not available any more
```

Window 2 was blocked for about 7 seconds on the UPDLOCK. When it could read the row, the car was already Reserved, so only **one booking succeeded**.

**Part B, without locks (the race condition).** Both windows read car 19 as Available, because a normal SELECT releases its shared lock straight away. Window 1 booked it. Window 2's insert failed on the filtered unique index `UX_Bookings_ActiveVehicle` with `2601 Cannot insert duplicate key ... (19)`. So even badly written code cannot sell one car twice. The constraint is the last line of defence.

**Part C, dirty read.** Window 1 changed a price to 1 without committing and later rolled back. Window 2 with READ UNCOMMITTED saw the price 1 (a dirty read). With READ COMMITTED it waited and then saw the real price, 9,400,000.

### Concurrency problems and the isolation levels

| Problem | Meaning | How we avoid it |
|---|---|---|
| Race condition | Two sessions check the same condition, and both act on it | UPDLOCK + HOLDLOCK on the checked row, plus a unique index |
| Dirty read | Reading data that another transaction has not committed yet | READ COMMITTED (default), never READ UNCOMMITTED |
| Non-repeatable read | The same row gives different values inside one transaction | HOLDLOCK keeps the lock until commit (REPEATABLE READ behaviour for that row) |
| Phantom read | New rows appear when the same range is read again | HOLDLOCK takes a range lock (SERIALIZABLE behaviour for that key) |
| Lost update | Two sessions read, then both update, and one change is lost | UPDLOCK: only one session can hold the update lock at a time |
| Deadlock | Two sessions wait for each other forever | All procedures lock rows in the same order (car or booking first), keep transactions short, and SQL Server kills one victim (error 1205), which is rolled back |

| Isolation level | Dirty read | Non-repeatable read | Phantom |
|---|---|---|---|
| READ UNCOMMITTED | possible | possible | possible |
| READ COMMITTED (our default) | no | possible | possible |
| REPEATABLE READ | no | no | possible |
| SERIALIZABLE | no | no | no |

## 6. How to run it in SSMS

1. Run `ddl.sql`, `dml.sql`, `triggers.sql` and `transactions.sql`.
2. Run `transactions_demo.sql` and look at the Before/After result grids.
3. Open `concurrency_session1.sql` and `concurrency_session2.sql` in two query windows. Select Part A in window 1 and press F5, then within 10 seconds do the same in window 2. Repeat for Part B and Part C.

## 7. Screenshots of the real output

These screenshots show the real output of `transactions_demo.sql` and of the two concurrency windows, taken from `transactions_test_output.txt` and `concurrency_test_output.txt` (SQL Server 2022, run on 30 Nov 2026). The image files are also in the `screenshots/` folder.

**Scenario 1: booking a vehicle + reserving stock (COMMIT, then two ROLLBACK cases)**

![Scenario 1](screenshots/01_scenario1_booking.png)

**Scenario 2: assigning a consultant + updating availability**

![Scenario 2](screenshots/02_scenario2_consultant.png)

**Scenario 3: recording a payment + generating an invoice**

![Scenario 3](screenshots/03_scenario3_payment.png)

**SAVE TRANSACTION**

![Savepoint](screenshots/04_savepoint.png)

**Concurrent double booking of the same car (Part A and Part B)**

![Concurrency A and B](screenshots/05_concurrency_double_booking.png)

**Dirty read vs READ COMMITTED (Part C)**

![Concurrency C](screenshots/06_concurrency_dirty_read.png)
