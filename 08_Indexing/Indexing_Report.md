# Indexing Strategy and Query Performance Report

**Smart Car Showroom Management System** · Microsoft SQL Server 2022

Files: `indexes.sql` (final indexes) and `indexing_experiments.sql` (experiments 1 and 3). Experiment 2, views vs direct queries, is in `07_Views/view_latency_test.sql`. The real outputs are in `indexes_output.txt` and `indexing_experiments_output.txt`.

Test data (`large_dataset.sql`, loaded in 7 seconds): 20,030 customers, 50,040 vehicles, 100,036 inquiries, 20,016 bookings and 20,024 payments. All numbers below were measured on this data with `SET STATISTICS IO ON` and `SET STATISTICS TIME ON`. Nothing was estimated or made up.

## 1. Indexing strategy

**Already created by ddl.sql:**

- a **clustered** index on every primary key, so the rows are stored in ID order;
- a **nonclustered unique** index for every UNIQUE constraint. These cover the chassis number search (`UQ_Vehicles_VIN`), the customer phone and CNIC searches (`UQ_Customers_Phone`, `UQ_Customers_CNIC`) and the make/model search (`UQ_CarModels_MakeModelVariant`), so we did **not** add extra indexes on these columns;
- the filtered unique index `UX_Bookings_ActiveVehicle`, which stops double booking.

**Added in indexes.sql** (all nonclustered, only for searches the app really runs):

| # | Index | Type | Used by |
|---|---|---|---|
| 1 | IX_Vehicles_BranchID_VehicleStatus (BranchID, VehicleStatus) | composite | branch stock screen, Branch_Inventory_View, available cars per branch |
| 2 | IX_Vehicles_CarModelID_BranchID_VehicleStatus (CarModelID, BranchID, VehicleStatus) | composite | "available Corollas in Islamabad" search |
| 3 | IX_Inquiries_ConsultantID_InquiryStatus (ConsultantID, InquiryStatus) | composite | consultant lead list, consultant availability trigger |
| 4 | IX_Inquiries_InquiryStatus (InquiryStatus) | single | lead pipeline (all New leads) |
| 5 | IX_Payments_PaymentDate (PaymentDate) | single, transaction timestamp | daily / monthly finance reports |
| 6 | IX_Payments_BookingID (BookingID) | single, foreign key | balance check in every payment and in the trigger |
| 7 | IX_InventoryTransactions_TransactionDate (TransactionDate) | single, transaction timestamp | parts movement report |

In a composite index, the column order matters. Index 1 starts with BranchID, so it also serves searches on BranchID alone. That is why there is no separate BranchID index.

## 2. Experiment 1: the same queries without and with the indexes

| Query | Logical reads without | Logical reads with | CPU / elapsed ms without | CPU / elapsed ms with | Plan without → with |
|---|---|---|---|---|---|
| Q1 car stock of branch 2 by status | 699 | **37** | 8 / 7 | 8 / 6 | clustered scan → index seek on index 1 |
| Q2 available cars of model 5 in branch 2 | 699 | **197** | 6 / 5 | 2 / 0 | clustered scan → index seek on index 2 + key lookups |
| Q3 number of New leads | 987 | **34** | 11 / 10 | 2 / 1 | clustered scan → index seek on index 4 |
| Q4 active leads of consultant 3 | 987 | **50** | 12 / 13 | 4 / 4 | clustered scan → 5 seeks on index 3 (one per status) |
| Q5 payments of the last 1 day | 137 | **45** | 0 / 1 | 0 / 0 | clustered scan → index seek on index 5 + key lookups |
| Q6 payments of the last 7 days | 137 | 137 | 0 / 2 | 0 / 1 | clustered scan in both cases |

Execution plan of Q2 (`SET SHOWPLAN_TEXT`), without the index:

```
Clustered Index Scan (PK_Vehicles)  WHERE CarModelID = 5 AND BranchID = 2 AND VehicleStatus = 'Available'
```

and with the index:

```
Nested Loops
  Index Seek (IX_Vehicles_CarModelID_BranchID_VehicleStatus)  SEEK CarModelID = 5 AND BranchID = 2 AND ...
  Clustered Index Seek (PK_Vehicles)  -- key lookup for VIN, Colour, SellingPrice
```

**What we learned.**

- When the index has all the columns the query needs (Q1, Q3 and Q4 only count rows), SQL Server reads only the small index and not the table. Logical reads drop by 19 to 29 times.
- Q2 and Q5 return columns that are not in the index, so for every match SQL Server makes a **key lookup** into the clustered index. This is still much cheaper than scanning the table, as long as only a few rows match.
- **Q6 is an honest negative result.** Seven days of payments is too many rows for this small table (only 137 pages). One key lookup per row would cost more than reading the whole table, so the optimizer ignored the index and chose the scan. An index does not always help. The optimizer uses it only when it is cheaper.
- At this data size the time differences are a few milliseconds, because all pages are already in memory. **Logical reads** are the reliable measure. On a busy server, or when pages have to come from disk, fewer reads means much less time.

## 3. Experiment 3: write overhead

The 100,036 inquiry rows were inserted, and then the 14,367 New rows were updated to Contacted, in a copy of the Inquiries table. This was done once with only the clustered primary key, and once with 4 extra nonclustered indexes. Each run was repeated 3 times, and the table shows the average.

| | Only primary key | With 4 extra indexes | Difference |
|---|---|---|---|
| INSERT 100,036 rows | 180 ms | 1,445 ms | about 8 times slower |
| UPDATE InquiryStatus (New → Contacted) | 187 ms | 522 ms | about 2.8 times slower |
| Pages used | 1,904 (table) | 1,904 + 274 + 391 + 176 + 329 = 3,074 | about 61 % more storage |

Every extra index is another sorted copy of some columns, and SQL Server must update it on every INSERT. On an UPDATE it must also update every index that contains the changed column (here, the two indexes with InquiryStatus).

## 4. Read / write trade-off

Our system has many more reads than writes. Consultants search cars and leads all day, while a booking or a payment is written only a few times per hour. So a few well-chosen indexes are worth their write cost. Following the brief, we avoided unnecessary indexes:

- no index on columns that already have a UNIQUE index (phone, VIN, CNIC, make/model);
- no single BranchID index, because the composite index 1 already starts with BranchID;
- no indexes on small lookup tables (Roles, Branches, Workshops), where a scan of 1 or 2 pages is already the fastest way.

## 5. How to run it in SSMS

1. Run `ddl.sql`, `dml.sql`, `triggers.sql`, `transactions.sql`, `views.sql`, `indexes.sql` and then `large_dataset.sql`.
2. Turn on **Include Actual Execution Plan** (Ctrl+M) and run `indexing_experiments.sql`.
3. Compare the Messages tab (logical reads, CPU and elapsed time) and the plans of the "WITHOUT INDEXES" and "WITH INDEXES" parts. The last result grid shows the write overhead. The final indexes are in place again at the end of the script.
