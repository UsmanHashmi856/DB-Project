-- MIS Report Queries - Smart Car Showroom Management System
-- The same queries that services/reporting_service.py runs for the
-- Streamlit Reports page. In the app the filters are ? parameters;
-- here they are variables so the file can be run in SSMS.
-- required by SQL Server for the filtered index on Bookings
SET QUOTED_IDENTIFIER ON;
GO
-- use the project database
USE SmartCarShowroomDB;
GO

-- report filters: last one year, all branches, and the branch used for the drill-down
DECLARE @DateFrom DATE = DATEADD(YEAR, -1, CAST(GETDATE() AS DATE));
DECLARE @DateTo DATE = CAST(GETDATE() AS DATE);
DECLARE @BranchID INT = NULL;          -- NULL = all branches
DECLARE @DrillBranch VARCHAR(80) = 'Lahore Gulberg Showroom';

-- Report 01: sales by branch
SELECT BranchName, COUNT(*) AS CarsBooked, SUM(NetPrice) AS SalesValue, SUM(DiscountAmount) AS TotalDiscount
FROM Sales_Report_View
WHERE BookingStatus <> 'Cancelled' AND CAST(BookingDate AS DATE) BETWEEN @DateFrom AND @DateTo
  AND (@BranchID IS NULL OR BranchID = @BranchID)
GROUP BY BranchName
ORDER BY SalesValue DESC;

-- Report 01 drill-down: the bookings behind one branch
SELECT BookingID, BookingDate, Make + ' ' + ModelName AS CarModel, ConsultantName,
       SalePrice, DiscountAmount, NetPrice, BookingStatus, DeliveryDate
FROM Sales_Report_View
WHERE BookingStatus <> 'Cancelled' AND BranchName = @DrillBranch
  AND CAST(BookingDate AS DATE) BETWEEN @DateFrom AND @DateTo
ORDER BY BookingDate DESC;

-- Report 02: sales by model
SELECT Make + ' ' + ModelName AS CarModel, COUNT(*) AS CarsBooked, SUM(NetPrice) AS SalesValue
FROM Sales_Report_View
WHERE BookingStatus <> 'Cancelled' AND CAST(BookingDate AS DATE) BETWEEN @DateFrom AND @DateTo
  AND (@BranchID IS NULL OR BranchID = @BranchID)
GROUP BY Make, ModelName
ORDER BY CarsBooked DESC, SalesValue DESC;

-- Report 03: monthly sales
SELECT CONVERT(CHAR(7), BookingDate, 120) AS SalesMonth, COUNT(*) AS CarsBooked, SUM(NetPrice) AS SalesValue
FROM Sales_Report_View
WHERE BookingStatus <> 'Cancelled' AND CAST(BookingDate AS DATE) BETWEEN @DateFrom AND @DateTo
  AND (@BranchID IS NULL OR BranchID = @BranchID)
GROUP BY CONVERT(CHAR(7), BookingDate, 120)
ORDER BY SalesMonth;

-- Report 04: available vehicles per branch
SELECT BranchName, COUNT(*) AS AvailableCars, SUM(SellingPrice) AS ListValue
FROM Available_Vehicles_View
GROUP BY BranchName
ORDER BY AvailableCars DESC;

-- Report 05: reserved vehicles
SELECT v.VehicleID, v.VIN, cm.Make + ' ' + cm.ModelName AS CarModel, b.BranchName, v.SellingPrice, v.StockInDate
FROM Vehicles v
JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
JOIN Branches b ON b.BranchID = v.BranchID
WHERE v.VehicleStatus = 'Reserved'
ORDER BY v.StockInDate;

-- Report 06: vehicle stock ageing
SELECT CASE WHEN DaysInStock <= 30 THEN '0-30 days'
            WHEN DaysInStock <= 60 THEN '31-60 days'
            WHEN DaysInStock <= 90 THEN '61-90 days'
            ELSE 'Over 90 days' END AS AgeGroup,
       COUNT(*) AS Cars, MIN(DaysInStock) AS SortKey
FROM Available_Vehicles_View
GROUP BY CASE WHEN DaysInStock <= 30 THEN '0-30 days'
              WHEN DaysInStock <= 60 THEN '31-60 days'
              WHEN DaysInStock <= 90 THEN '61-90 days'
              ELSE 'Over 90 days' END
ORDER BY SortKey;

-- Inventory utilization per branch
SELECT BranchName, AvailableCars, ReservedCars, SoldNotDelivered, CarStockValue,
       AvgDaysInStock, PartsInStock, LowStockParts
FROM Branch_Inventory_View
ORDER BY BranchID;

-- Report 07: inquiry status distribution
SELECT InquiryStatus, COUNT(*) AS Inquiries
FROM Inquiries
WHERE CAST(InquiryDate AS DATE) BETWEEN @DateFrom AND @DateTo
  AND (@BranchID IS NULL OR BranchID = @BranchID)
GROUP BY InquiryStatus
ORDER BY Inquiries DESC;

-- Report 08: consultant performance
SELECT u.FullName AS Consultant, b.BranchName,
       COUNT(i.InquiryID) AS Leads,
       SUM(CASE WHEN i.InquiryStatus IN ('Booked', 'Delivered') THEN 1 ELSE 0 END) AS Won,
       SUM(CASE WHEN i.InquiryStatus = 'Lost' THEN 1 ELSE 0 END) AS Lost,
       CAST(100.0 * SUM(CASE WHEN i.InquiryStatus IN ('Booked', 'Delivered') THEN 1 ELSE 0 END)
            / NULLIF(COUNT(i.InquiryID), 0) AS DECIMAL(5,1)) AS ConversionPercent
FROM Sales_Consultants sc
JOIN Users u ON u.UserID = sc.UserID
LEFT JOIN Branches b ON b.BranchID = u.BranchID
LEFT JOIN Inquiries i ON i.ConsultantID = sc.ConsultantID
                     AND CAST(i.InquiryDate AS DATE) BETWEEN @DateFrom AND @DateTo
WHERE (@BranchID IS NULL OR u.BranchID = @BranchID)
GROUP BY u.FullName, b.BranchName
ORDER BY Won DESC, Leads DESC;

-- Report 09: lead response time (hours from inquiry to first real contact)
SELECT u.FullName AS Consultant, COUNT(*) AS LeadsContacted,
       AVG(DATEDIFF(MINUTE, i.InquiryDate, f.FirstContact) / 60.0) AS AvgHoursToFirstContact
FROM Inquiries i
JOIN (SELECT InquiryID, MIN(ActivityDate) AS FirstContact
      FROM Consultant_Activities
      WHERE ActivityType <> 'Assigned'
      GROUP BY InquiryID) f ON f.InquiryID = i.InquiryID
JOIN Sales_Consultants sc ON sc.ConsultantID = i.ConsultantID
JOIN Users u ON u.UserID = sc.UserID
WHERE CAST(i.InquiryDate AS DATE) BETWEEN @DateFrom AND @DateTo
  AND (@BranchID IS NULL OR i.BranchID = @BranchID)
GROUP BY u.FullName
ORDER BY AvgHoursToFirstContact;

-- Report 10: booking-to-delivery time
SELECT BranchName, COUNT(*) AS DeliveredCars, AVG(DaysToDeliver * 1.0) AS AvgDays,
       MIN(DaysToDeliver) AS MinDays, MAX(DaysToDeliver) AS MaxDays
FROM Sales_Report_View
WHERE BookingStatus <> 'Cancelled' AND DeliveryDate IS NOT NULL
  AND CAST(BookingDate AS DATE) BETWEEN @DateFrom AND @DateTo
  AND (@BranchID IS NULL OR BranchID = @BranchID)
GROUP BY BranchName
ORDER BY AvgDays;

-- Reports 11, 12, 13: total payments, total expenses and financial summary per branch and month
SELECT BranchName, YearNo, MonthNo, Income, Refunds, Expenses,
       Income - Refunds - Expenses AS NetCashFlow, MonthlyBudget
FROM Finance_Summary_View
WHERE DATEFROMPARTS(YearNo, MonthNo, 1) BETWEEN DATEFROMPARTS(YEAR(@DateFrom), MONTH(@DateFrom), 1) AND @DateTo
  AND (@BranchID IS NULL OR BranchID = @BranchID)
ORDER BY YearNo, MonthNo, BranchName;

-- Report 11: total payments by type and method
SELECT PaymentType, PaymentMethod, COUNT(*) AS Payments, SUM(Amount) AS Total
FROM Payments
WHERE CAST(PaymentDate AS DATE) BETWEEN @DateFrom AND @DateTo
GROUP BY PaymentType, PaymentMethod
ORDER BY PaymentType, Total DESC;

-- Report 12: total expenses by category
SELECT Category, COUNT(*) AS Expenses, SUM(Amount) AS Total
FROM Expenses
WHERE ExpenseDate BETWEEN @DateFrom AND @DateTo
GROUP BY Category
ORDER BY Total DESC;

-- profit by car model
SELECT CarModel, COUNT(*) AS CarsSold, SUM(ActualSalePrice) AS Revenue, SUM(ActualMargin) AS Margin
FROM Vehicle_Profit_View
WHERE ActualSalePrice IS NOT NULL
GROUP BY CarModel
ORDER BY Margin DESC;

-- Report 14: pending approvals and approval workflow statistics
SELECT RequestType, COUNT(*) AS Pending, MAX(DATEDIFF(HOUR, RequestDate, GETDATE())) AS OldestHours
FROM Approval_Workflow_View
WHERE RequestStatus = 'Pending'
GROUP BY RequestType;

-- approval statistics: requests and average hours to decide
SELECT RequestType, RequestStatus, COUNT(*) AS Requests, AVG(HoursToDecide * 1.0) AS AvgHoursToDecide
FROM Approval_Workflow_View
GROUP BY RequestType, RequestStatus
ORDER BY RequestType, RequestStatus;

-- Report 15: workshop job statistics
SELECT ISNULL(WorkshopName, 'Not assigned') AS Workshop, JobStatus, COUNT(*) AS Jobs,
       SUM(CASE WHEN IsOverdue = 'Yes' THEN 1 ELSE 0 END) AS Overdue,
       SUM(ServiceCharge) AS ServiceIncome, SUM(PartsCost) AS PartsCost
FROM Workshop_Job_View
WHERE (@BranchID IS NULL OR BranchID = @BranchID)
GROUP BY WorkshopName, JobStatus
ORDER BY Workshop, JobStatus;

-- Report 16: low-stock parts
SELECT p.PartNumber, p.PartName, b.BranchName, l.Quantity, l.ReorderLevel
FROM Low_Stock_Parts_View l
JOIN Parts p ON p.PartID = l.PartID
JOIN Branches b ON b.BranchID = l.BranchID
ORDER BY l.Quantity;
GO
