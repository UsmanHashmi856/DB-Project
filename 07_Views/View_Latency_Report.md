# Views and Performance Comparison Report

**Smart Car Showroom Management System** · Microsoft SQL Server 2022

Files: `views.sql` (10 views with a quick test of each) and `view_latency_test.sql` (experiment 2). The real outputs are in `views_test_output.txt` and `view_latency_output.txt`. Permissions on the views are given in `04_SQL/rbac.sql`.

## 1. The views

| View | Purpose | Who may use it |
|---|---|---|
| Available_Vehicles_View | cars that can be sold now, with model, branch and days in stock. **No purchase cost or margin** | Sales, Inventory, Admin |
| Consultant_Lead_View | every lead with customer contact, consultant, last activity and days open | Sales, Admin |
| Finance_Summary_View | income, refunds and expenses per branch per month, with the budget | Finance, Admin |
| Workshop_Job_View | service jobs with customer, car, workshop, parts cost and an overdue flag | Workshop, Admin |
| Branch_Inventory_View | car stock counts, stock value, stock ageing and low-stock parts per branch | Inventory, Admin |
| Vehicle_Profit_View | purchase cost, selling price and margin of every car | Finance, Admin |
| Sales_Report_View | MIS report: bookings by branch, model and consultant, booking-to-delivery days | Finance, Admin |
| Approval_Workflow_View | each request, who asked, who decided and how many hours it took | Finance, Admin |
| Low_Stock_Parts_View | parts at or below the reorder level, created **WITH CHECK OPTION** | Inventory, Workshop |
| Vehicle_Basic_View | name, VIN, colour, status and selling price of every car, **no purchase cost** (used for bookings, invoices and service jobs) | Sales, Workshop, Finance |

The views are used for:

- **complex joins**: Sales_Report_View joins 6 tables;
- **reporting**: finance, sales and approval reports;
- **data abstraction**: the app reads one view instead of writing the joins again;
- **restricted information and role-specific visibility**: the Sales_Role has **DENY SELECT on the Vehicles table** and on Vehicle_Profit_View, so a consultant can only see cars through Available_Vehicles_View, which has no purchase cost. `rbac.sql` test 02 shows `The SELECT permission was denied on the object 'Vehicles'` for app_sales, and test 01 shows that the same user can read Available_Vehicles_View.

WITH CHECK OPTION test: an update through Low_Stock_Parts_View that would set the quantity to 100 (which takes the row out of the view) was refused with error 550.

## 2. Experiment 2: views vs direct queries

Test data: 20,030 customers, 50,040 cars, 100,036 inquiries, 20,016 bookings and 20,024 payments (`large_dataset.sql`), with the indexes from `indexes.sql`. Each report was written twice, once on the base tables and once through the view, and measured with `SET STATISTICS IO ON` and `SET STATISTICS TIME ON`. Because one run takes only a few milliseconds, each report was also run 20 times in a loop and the average is shown.

| Report | Logical reads, direct | Logical reads, view | CPU / elapsed ms, direct | CPU / elapsed ms, view | Avg ms over 20 runs, direct | Avg ms over 20 runs, view |
|---|---|---|---|---|---|---|
| R1 available cars per branch | Vehicles 699, Branches 10 | Vehicles 699, Branches 10 | 8 / 7 | 8 / 7 | 1.20 | 1.50 |
| R2 sales by branch and make | Vehicles 195, Bookings 159, Car_Models 2, Branches 2 | the same | 32 / 33 | 32 / 33 | 28.65 | 30.35 |
| R3 latest 20 open leads of a consultant | Inquiries 987, Customers 48 | the same | 12 / 14 | 12 / 17 | 12.30 | 12.20 |

**Execution plans.** The text plan of R1 (`SET SHOWPLAN_TEXT ON`) was the same for the direct query and the view:

```
Nested Loops (Inner Join)
  Hash Match (Aggregate)  <- COUNT / AVG per branch
    Clustered Index Scan  PK_Vehicles  WHERE VehicleStatus = 'Available'
  Clustered Index Seek    PK_Branches
```

Car_Models does not appear in either plan. The join to it cannot change the result, because every car has exactly one model (a NOT NULL foreign key), so the optimizer removed it in both versions. In R3, the view's `LastActivity` subquery and its extra LEFT JOINs were removed in the same way, because the query did not use those columns.

## 3. What the results mean

- **The view and the direct query do the same work.** The logical reads are exactly the same in all three reports, and the plans are the same. The differences in milliseconds (for example 1.20 vs 1.50 ms in R1, while in R3 the view was a little faster, 12.20 vs 12.30 ms) are only a few milliseconds, which is normal timing noise on a shared machine, not a real speed difference.
- **A normal SQL Server view does not store data.** It is a saved SELECT statement. When we query a view, SQL Server puts the view definition into our query (view expansion) and optimizes the combined query against the base tables. So a view is **not automatically faster**. The speed comes from the indexes on the base tables, which a view uses in the same way as a direct query.
- **Why we still use views.** They are shorter to write, the joins are written once, and above all they are a security layer. We can give a role access to the view and deny access to the table behind it.
- A view only becomes physically faster if it is an *indexed view* (WITH SCHEMABINDING plus a unique clustered index). This stores the result, but slows down every insert and update on the base tables, so we did not need it here.

## 4. How to run it in SSMS

1. Run `views.sql` after `transactions.sql`, and `rbac.sql` after it.
2. For the comparison, run `large_dataset.sql` and then `indexes.sql`, turn on **Include Actual Execution Plan** (Ctrl+M) and run `view_latency_test.sql`. Compare the Messages tab (reads and times) and the Execution plan tab for each direct/view pair.
