"""MIS report queries. All numbers come from SQL Server; nothing is hard-coded.

Most reports read the views, so the Finance and Inventory roles can run them with their
limited database permissions. Every function returns a pandas DataFrame."""
from services.database_service import fetch_df, fetch_one


def _sales_filter(date_from, date_to, branch_id):
    sql = " WHERE BookingStatus <> 'Cancelled' AND CAST(BookingDate AS DATE) BETWEEN ? AND ?"
    params = [date_from, date_to]
    if branch_id:
        sql += " AND BranchID = ?"
        params.append(branch_id)
    return sql, params


# Sales
def sales_by_branch(user, date_from, date_to, branch_id=None):
    where, params = _sales_filter(date_from, date_to, branch_id)
    return fetch_df(user, f"""SELECT BranchName, COUNT(*) AS CarsBooked, SUM(NetPrice) AS SalesValue,
                                     SUM(DiscountAmount) AS TotalDiscount
                              FROM Sales_Report_View {where}
                              GROUP BY BranchName ORDER BY SalesValue DESC""", params)


def sales_by_model(user, date_from, date_to, branch_id=None):
    where, params = _sales_filter(date_from, date_to, branch_id)
    return fetch_df(user, f"""SELECT Make + ' ' + ModelName AS CarModel, COUNT(*) AS CarsBooked, SUM(NetPrice) AS SalesValue
                              FROM Sales_Report_View {where}
                              GROUP BY Make, ModelName ORDER BY CarsBooked DESC, SalesValue DESC""", params)


def monthly_sales(user, date_from, date_to, branch_id=None):
    where, params = _sales_filter(date_from, date_to, branch_id)
    return fetch_df(user, f"""SELECT CONVERT(CHAR(7), BookingDate, 120) AS SalesMonth, COUNT(*) AS CarsBooked,
                                     SUM(NetPrice) AS SalesValue
                              FROM Sales_Report_View {where}
                              GROUP BY CONVERT(CHAR(7), BookingDate, 120) ORDER BY SalesMonth""", params)


def sales_details(user, date_from, date_to, branch_name):
    """Drill-down: the bookings behind one bar of the branch chart."""
    return fetch_df(user, """SELECT BookingID, BookingDate, Make + ' ' + ModelName AS CarModel, ConsultantName,
                                    SalePrice, DiscountAmount, NetPrice, BookingStatus, DeliveryDate
                             FROM Sales_Report_View
                             WHERE BookingStatus <> 'Cancelled' AND BranchName = ?
                               AND CAST(BookingDate AS DATE) BETWEEN ? AND ?
                             ORDER BY BookingDate DESC""", (branch_name, date_from, date_to))


def booking_to_delivery(user, date_from, date_to, branch_id=None):
    where, params = _sales_filter(date_from, date_to, branch_id)
    return fetch_df(user, f"""SELECT BranchName, COUNT(*) AS DeliveredCars, AVG(DaysToDeliver * 1.0) AS AvgDays,
                                     MIN(DaysToDeliver) AS MinDays, MAX(DaysToDeliver) AS MaxDays
                              FROM Sales_Report_View {where} AND DeliveryDate IS NOT NULL
                              GROUP BY BranchName ORDER BY AvgDays""", params)


# Leads and consultants (Administrator)
def inquiry_status_distribution(user, date_from, date_to, branch_id=None):
    sql = """SELECT InquiryStatus, COUNT(*) AS Inquiries FROM Inquiries
             WHERE CAST(InquiryDate AS DATE) BETWEEN ? AND ?"""
    params = [date_from, date_to]
    if branch_id:
        sql += " AND BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " GROUP BY InquiryStatus ORDER BY Inquiries DESC", params)


def consultant_performance(user, date_from, date_to, branch_id=None):
    sql = """SELECT u.FullName AS Consultant, b.BranchName,
                    COUNT(i.InquiryID) AS Leads,
                    SUM(CASE WHEN i.InquiryStatus IN ('Booked', 'Delivered') THEN 1 ELSE 0 END) AS Won,
                    SUM(CASE WHEN i.InquiryStatus = 'Lost' THEN 1 ELSE 0 END) AS Lost,
                    CAST(100.0 * SUM(CASE WHEN i.InquiryStatus IN ('Booked', 'Delivered') THEN 1 ELSE 0 END)
                         / NULLIF(COUNT(i.InquiryID), 0) AS DECIMAL(5,1)) AS ConversionPercent
             FROM Sales_Consultants sc
             JOIN Users u ON u.UserID = sc.UserID
             LEFT JOIN Branches b ON b.BranchID = u.BranchID
             LEFT JOIN Inquiries i ON i.ConsultantID = sc.ConsultantID
                                  AND CAST(i.InquiryDate AS DATE) BETWEEN ? AND ?
             WHERE 1 = 1"""
    params = [date_from, date_to]
    if branch_id:
        sql += " AND u.BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " GROUP BY u.FullName, b.BranchName ORDER BY Won DESC, Leads DESC", params)


def lead_response_time(user, date_from, date_to, branch_id=None):
    """Hours from the inquiry to the consultant's first real contact (not the 'Assigned' row)."""
    sql = """SELECT u.FullName AS Consultant, COUNT(*) AS LeadsContacted,
                    AVG(DATEDIFF(MINUTE, i.InquiryDate, f.FirstContact) / 60.0) AS AvgHoursToFirstContact
             FROM Inquiries i
             JOIN (SELECT InquiryID, MIN(ActivityDate) AS FirstContact
                   FROM Consultant_Activities WHERE ActivityType <> 'Assigned'
                   GROUP BY InquiryID) f ON f.InquiryID = i.InquiryID
             JOIN Sales_Consultants sc ON sc.ConsultantID = i.ConsultantID
             JOIN Users u ON u.UserID = sc.UserID
             WHERE CAST(i.InquiryDate AS DATE) BETWEEN ? AND ?"""
    params = [date_from, date_to]
    if branch_id:
        sql += " AND i.BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " GROUP BY u.FullName ORDER BY AvgHoursToFirstContact", params)


# Inventory
def available_by_branch(user):
    return fetch_df(user, """SELECT BranchName, COUNT(*) AS AvailableCars, SUM(SellingPrice) AS ListValue
                             FROM Available_Vehicles_View GROUP BY BranchName ORDER BY AvailableCars DESC""")


def branch_inventory(user):
    return fetch_df(user, """SELECT BranchName, AvailableCars, ReservedCars, SoldNotDelivered, CarStockValue,
                                    AvgDaysInStock, PartsInStock, LowStockParts
                             FROM Branch_Inventory_View ORDER BY BranchID""")


def reserved_vehicles(user):
    return fetch_df(user, """SELECT v.VehicleID, v.VIN, cm.Make + ' ' + cm.ModelName AS CarModel, b.BranchName,
                                    v.SellingPrice, v.StockInDate
                             FROM Vehicles v
                             JOIN Car_Models cm ON cm.CarModelID = v.CarModelID
                             JOIN Branches b ON b.BranchID = v.BranchID
                             WHERE v.VehicleStatus = 'Reserved' ORDER BY v.StockInDate""")


def stock_ageing(user):
    return fetch_df(user, """SELECT CASE WHEN DaysInStock <= 30 THEN '0-30 days'
                                         WHEN DaysInStock <= 60 THEN '31-60 days'
                                         WHEN DaysInStock <= 90 THEN '61-90 days'
                                         ELSE 'Over 90 days' END AS AgeGroup,
                                    COUNT(*) AS Cars, MIN(DaysInStock) AS SortKey
                             FROM Available_Vehicles_View
                             GROUP BY CASE WHEN DaysInStock <= 30 THEN '0-30 days'
                                           WHEN DaysInStock <= 60 THEN '31-60 days'
                                           WHEN DaysInStock <= 90 THEN '61-90 days'
                                           ELSE 'Over 90 days' END
                             ORDER BY SortKey""")


def low_stock_parts(user):
    return fetch_df(user, """SELECT p.PartNumber, p.PartName, b.BranchName, l.Quantity, l.ReorderLevel
                             FROM Low_Stock_Parts_View l
                             JOIN Parts p ON p.PartID = l.PartID
                             JOIN Branches b ON b.BranchID = l.BranchID
                             ORDER BY l.Quantity""")


# Finance
def finance_summary(user, date_from, date_to, branch_id=None):
    sql = """SELECT BranchName, YearNo, MonthNo, Income, Refunds, Expenses,
                    Income - Refunds - Expenses AS NetCashFlow, MonthlyBudget
             FROM Finance_Summary_View
             WHERE DATEFROMPARTS(YearNo, MonthNo, 1) BETWEEN DATEFROMPARTS(YEAR(?), MONTH(?), 1) AND ?"""
    params = [date_from, date_from, date_to]
    if branch_id:
        sql += " AND BranchID = ?"
        params.append(branch_id)
    df = fetch_df(user, sql + " ORDER BY YearNo, MonthNo, BranchName", params)
    if not df.empty:
        df["Month"] = df["YearNo"].astype(str) + "-" + df["MonthNo"].astype(str).str.zfill(2)
    return df


def payment_totals(user, date_from, date_to):
    return fetch_df(user, """SELECT PaymentType, PaymentMethod, COUNT(*) AS Payments, SUM(Amount) AS Total
                             FROM Payments WHERE CAST(PaymentDate AS DATE) BETWEEN ? AND ?
                             GROUP BY PaymentType, PaymentMethod ORDER BY PaymentType, Total DESC""", (date_from, date_to))


def expense_totals(user, date_from, date_to):
    return fetch_df(user, """SELECT Category, COUNT(*) AS Expenses, SUM(Amount) AS Total
                             FROM Expenses WHERE ExpenseDate BETWEEN ? AND ?
                             GROUP BY Category ORDER BY Total DESC""", (date_from, date_to))


def profit_by_model(user):
    return fetch_df(user, """SELECT CarModel, COUNT(*) AS CarsSold, SUM(ActualSalePrice) AS Revenue,
                                    SUM(ActualMargin) AS Margin
                             FROM Vehicle_Profit_View WHERE ActualSalePrice IS NOT NULL
                             GROUP BY CarModel ORDER BY Margin DESC""")


# Approvals and workshop
def pending_approvals(user):
    return fetch_df(user, """SELECT RequestType, COUNT(*) AS Pending,
                                    MAX(DATEDIFF(HOUR, RequestDate, GETDATE())) AS OldestHours
                             FROM Approval_Workflow_View WHERE RequestStatus = 'Pending'
                             GROUP BY RequestType""")


def approval_statistics(user):
    return fetch_df(user, """SELECT RequestType, RequestStatus, COUNT(*) AS Requests, AVG(HoursToDecide * 1.0) AS AvgHoursToDecide
                             FROM Approval_Workflow_View GROUP BY RequestType, RequestStatus
                             ORDER BY RequestType, RequestStatus""")


def workshop_statistics(user, branch_id=None):
    sql = """SELECT ISNULL(WorkshopName, 'Not assigned') AS Workshop, JobStatus, COUNT(*) AS Jobs,
                    SUM(CASE WHEN IsOverdue = 'Yes' THEN 1 ELSE 0 END) AS Overdue,
                    SUM(ServiceCharge) AS ServiceIncome, SUM(PartsCost) AS PartsCost
             FROM Workshop_Job_View"""
    params = []
    if branch_id:
        sql += " WHERE BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " GROUP BY WorkshopName, JobStatus ORDER BY Workshop, JobStatus", params)


def scalar_row(user, sql, params=()):
    return fetch_one(user, sql, params)
