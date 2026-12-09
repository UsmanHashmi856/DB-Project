# Test Cases and Results

Smart Car Showroom Management System · run on 23 Nov 2026 12:47 against SQL Server 2022

These are automated integration tests (`smart_car_showroom/tests/test_integration.py`, pytest). They call the same Python service functions and Streamlit pages that the app uses, with the real SQL Server logins of each role. The **Actual result** column is written by the test itself while it runs, so nothing here is typed by hand.

| Test ID | Feature | Input | Expected result | Actual result | Pass/Fail |
|---|---|---|---|---|---|
| T01 | Authentication | admin / Admin@123 | Login works, role Administrator | logged in as System Administrator, role Administrator | **Pass** |
| T02 | Authentication | admin / wrong password; unknown user | Login refused (None) for both | wrong password -> None, unknown user -> None | **Pass** |
| T03 | Authentication (page) | Login form with a wrong password | Error 'Invalid username or password.', no session | page shows: Invalid username or password. | **Pass** |
| T04 | Logout | Click Log out in the sidebar | Session cleared, login form shown | before: logged in=True; after Log out: logged in=False, login form shown=True | **Pass** |
| T05 | Unauthorized page access | Sales consultant opens the Users page | 'Unauthorized' error, page does not run | page shows: Unauthorized: your role cannot open this page. | **Pass** |
| T06 | Backend authorization | Sales consultant calls create_user() | PermissionError | PermissionError: You are not allowed to do this. | **Pass** |
| T07 | Password hashing / user status | Admin creates a user, then deactivates it | bcrypt hash stored; login works, then fails after deactivation | stored hash starts $2b$10$...; login active=True, after deactivation=False | **Pass** |
| T08 | Add customer | New customer by sales consultant | Customer row saved | CustomerID 32 saved (Test Customer, Lahore) | **Pass** |
| T09 | Edit customer | Change name and city | New values saved | now Edited Name, Karachi | **Pass** |
| T10 | Duplicate customer | Same CNIC twice | Second insert rejected (UNIQUE) | Error: a customer with this CNIC already exists. | **Pass** |
| T11 | Register inquiry | Sales consultant registers an inquiry | Inquiry New, assigned to that consultant, 1 'Assigned' history row (trigger) | Inquiry 37: status New, consultant 1, 'Assigned' history rows 1 | **Pass** |
| T12 | Update inquiry | Status New -> Contacted | Status Contacted and a 'Call' activity row | status Contacted, activities ['Call', 'Assigned'] | **Pass** |
| T13 | Lead scoping | Consultant 2 changes consultant 1's inquiry | PermissionError | PermissionError: You can only change your own inquiries. | **Pass** |
| T14 | Assign consultant | Admin, automatic assignment (sp_AssignConsultant) | Least busy consultant of the branch assigned, status updated | assigned to consultant 8 (Maryam Javed), status now Busy | **Pass** |
| T15 | Add vehicle | Inventory manager adds a car | Car saved as Available | VehicleID 41, status Available | **Pass** |
| T16 | Duplicate VIN | Same VIN twice | Second insert rejected | Error: a vehicle with this VIN already exists. | **Pass** |
| T17 | Reserve vehicle | sp_CreateBooking on an Available car | Booking created, car Reserved, inquiry Booked | Booking 15; car Reserved; inquiry Booked | **Pass** |
| T18 | Reserve a reserved vehicle | Second booking of the same car | Error 50102, not available | Error: this vehicle is not available any more (already reserved or sold). | **Pass** |
| T19 | Invalid status change | Edit price of a Reserved car | Refused | Only an available car can be edited (reserved and sold cars are locked). | **Pass** |
| T20 | Record payment | Remaining payment by bank transfer | Payment + invoice saved, balance 0, car Sold | invoice INV-2026-0024 saved=1; balance 0; car Sold | **Pass** |
| T21 | Generate invoice (page) | Open the invoice on the Invoices page | Invoice text with the invoice number shown | invoice page shows INV-2026-0025: True | **Pass** |
| T22 | Invalid payment | Pay 99,000,000 on a 5,000,000 car | Error 50204, nothing saved | Error: amount must be more than zero and not more than the remaining balance. | **Pass** |
| T23 | Invalid payment | Amount 0; bank transfer without bank name | Both refused | amount 0 -> Amount must be more than 0. / bank payment without bank -> Error: bank name is required for bank payments. | **Pass** |
| T24 | Vehicle delivery | Deliver before and after full payment | Refused first, then car Delivered | before full payment: Error: the booking is not fully paid yet. / after: car Delivered | **Pass** |
| T25 | Submit request | Discount request of 120,000 | Request Pending, discount NOT applied yet | request 9 Pending; booking discount still 0 (not applied before approval) | **Pass** |
| T26 | Approve request | Admin approves the discount | Discount applied, history Submitted -> Approved | discount now 120,000; history ['Submitted', 'Approved'] | **Pass** |
| T27 | Reject request | Admin rejects a vehicle transfer | Request Rejected, car stays in its branch | request Rejected, car still in branch 1 | **Pass** |
| T28 | Unauthorized approval | Sales decides; Finance approves a discount; Workshop submits a refund | All refused, request still Pending | sales decides -> You are not allowed to do this. / finance approves a discount -> Error: you are not allowed to approve this type of request. / workshop submits refund -> Your role cannot submit a Refund request. / request still Pending | **Pass** |
| T29 | Issue parts | Issue 2 parts to a service job | Stock -2 (trigger), job In Progress | stock 40 -> 38; job 15 In Progress | **Pass** |
| T30 | Negative stock | Issue / adjust more than the stock | Refused, stock unchanged | issue -> Error: not enough parts in stock. / adjustment -> Error: not enough parts in stock for this issue. / stock stays 38 | **Pass** |
| T31 | Record procurement | Procurement request of 20, approved by Finance | Stock +20 and an expense row | stock 30 -> 50 after Finance approval; expense rows 1 | **Pass** |
| T32 | Successful transaction | Booking with discount and advance | Booking, payment and invoice all saved | booking 26, payments 1, invoices 1, car Reserved | **Pass** |
| T33 | Failed transaction / rollback | Booking with payment method 'Cheque' (not allowed) | Whole booking rolled back, car Available | The INSERT statement conflicted with the CHECK constraint "CK_Payments... / bookings for inquiry 0, car Available | **Pass** |
| T34 | Rollback (Python transaction) | Create consultant user with invalid specialization | User row rolled back too | consultant insert failed, Users rows for pytest.rb36517: 0 (user insert rolled back) | **Pass** |
| T35 | Concurrency | Two threads book the same car at the same moment | Exactly one succeeds | failed: Error: this vehicle is not available any more (already reserved or sold).; ok: 28 | **Pass** |
| T36 | RBAC (database) | Sales: SELECT Vehicles (purchase cost) | Permission denied (or blocked by trigger) | The SELECT permission was denied on the object 'Vehicles', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T37 | RBAC (database) | Sales: SELECT Vehicle_Profit_View | Permission denied (or blocked by trigger) | The SELECT permission was denied on the object 'Vehicle_Profit_View', database 'SmartCarShowroomDB', schema 'd | **Pass** |
| T38 | RBAC (database) | Sales: INSERT Expenses | Permission denied (or blocked by trigger) | The INSERT permission was denied on the object 'Expenses', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T39 | RBAC (database) | Workshop: SELECT Finance_Summary_View | Permission denied (or blocked by trigger) | The SELECT permission was denied on the object 'Finance_Summary_View', database 'SmartCarShowroomDB', schema ' | **Pass** |
| T40 | RBAC (database) | Workshop: UPDATE Part_Stock | Permission denied (or blocked by trigger) | The UPDATE permission was denied on the object 'Part_Stock', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T41 | RBAC (database) | Inventory: UPDATE Part_Stock | Permission denied (or blocked by trigger) | The UPDATE permission was denied on the object 'Part_Stock', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T42 | RBAC (database) | Inventory: SELECT Payments | Permission denied (or blocked by trigger) | The SELECT permission was denied on the object 'Payments', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T43 | RBAC (database) | Finance: UPDATE Vehicles | Permission denied (or blocked by trigger) | The SELECT permission was denied on the object 'Vehicles', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T44 | RBAC (database) | Finance: DELETE Payments | Permission denied (or blocked by trigger) | The DELETE permission was denied on the object 'Payments', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T45 | RBAC (database) | Admin login: DELETE Audit_Logs | Permission denied (or blocked by trigger) | The DELETE permission was denied on the object 'Audit_Logs', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T46 | RBAC (database) | Login role: SELECT Users | Permission denied (or blocked by trigger) | The SELECT permission was denied on the object 'Users', database 'SmartCarShowroomDB', schema 'dbo'. | **Pass** |
| T47 | RBAC (application) | Sales consultant adds a vehicle | PermissionError | PermissionError: You are not allowed to do this. | **Pass** |
| T48 | RBAC (application) | Workshop manager adds an expense | PermissionError | PermissionError: You are not allowed to do this. | **Pass** |
| T49 | RBAC (application) | Inventory manager creates a booking | PermissionError | PermissionError: You are not allowed to do this. | **Pass** |
| T50 | RBAC (application) | Finance officer issues parts | PermissionError | PermissionError: You are not allowed to do this. | **Pass** |
| T51 | RBAC (application) | Sales consultant reads audit logs | PermissionError | PermissionError: You are not allowed to do this. | **Pass** |

**Total: 51 of 51 passed.**

Performance tests (indexed vs non-indexed, views vs direct queries, write overhead) are in `08_Indexing/Indexing_Report.pdf` and `07_Views/View_Latency_Report.pdf`. The two-window SSMS concurrency test is in `05_Transactions/Transactions_Report.pdf`.

How to run: `cd smart_car_showroom` then `python -m pytest tests -v`.
