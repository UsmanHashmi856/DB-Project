"""Bookings and vehicle delivery. The work is done by the stored procedures."""
from services.auth_service import require_role
from services.database_service import fetch_df, run_procedure

ADMIN, SALES, FINANCE = "Administrator", "Sales Consultant", "Finance Officer"
PAYMENT_METHODS = ["Cash", "Bank Transfer", "Bank Leasing", "Installments"]

# Sales_Report_View and Vehicle_Basic_View are used here, so this query also works for the
# Sales and Finance roles, which may not read the Vehicles table or the consultant tables.
BOOKING_SQL = """
    SELECT bk.BookingID, bk.BookingDate, c.FullName AS CustomerName, c.Phone AS CustomerPhone,
           vb.Make + ' ' + vb.ModelName + ' ' + vb.Variant AS Car, vb.VIN, s.BranchName,
           s.ConsultantName, bk.SalePrice, bk.DiscountAmount, s.NetPrice,
           dbo.fn_BookingBalance(bk.BookingID) AS Balance,
           bk.BookingStatus, bk.DeliveryDate, bk.InquiryID, i.ConsultantID, s.BranchID
    FROM Bookings bk
    JOIN Sales_Report_View s ON s.BookingID = bk.BookingID
    JOIN Vehicle_Basic_View vb ON vb.VehicleID = bk.VehicleID
    JOIN Inquiries i ON i.InquiryID = bk.InquiryID
    JOIN Customers c ON c.CustomerID = i.CustomerID
"""


def list_bookings(user, status=None):
    sql = BOOKING_SQL + " WHERE 1 = 1"
    params = []
    if user["role"] == SALES:
        sql += " AND i.ConsultantID = ?"
        params.append(user["consultant_id"])
    if status:
        sql += " AND bk.BookingStatus = ?"
        params.append(status)
    return fetch_df(user, sql + " ORDER BY bk.BookingID DESC", params)


def open_inquiries_for_booking(user):
    sql = """SELECT i.InquiryID, c.FullName AS CustomerName, i.InquiryStatus, i.BranchID
             FROM Inquiries i JOIN Customers c ON c.CustomerID = i.CustomerID
             WHERE i.InquiryStatus NOT IN ('Booked', 'Delivered', 'Lost')"""
    params = []
    if user["role"] == SALES:
        sql += " AND i.ConsultantID = ?"
        params.append(user["consultant_id"])
    return fetch_df(user, sql + " ORDER BY i.InquiryID DESC", params)


def available_vehicles(user, branch_id=None):
    sql = """SELECT VehicleID, Make, ModelName, Variant, Colour, ManufactureYear, VehicleCondition,
                    SellingPrice, BranchID, BranchName, VIN, DaysInStock
             FROM Available_Vehicles_View"""
    params = []
    if branch_id:
        sql += " WHERE BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " ORDER BY Make, ModelName", params)


def create_booking(user, inquiry_id, vehicle_id, discount, advance, method):
    """sp_CreateBooking locks the car (UPDLOCK, HOLDLOCK), checks the discount limit, inserts the
    booking (the trigger reserves the car) and records the advance payment, all in one transaction."""
    require_role(user, ADMIN, SALES)
    if discount < 0 or advance < 0:
        raise ValueError("Discount and advance cannot be negative.")
    row = run_procedure(user, """
        DECLARE @id INT;
        EXEC sp_CreateBooking @p_InquiryID = ?, @p_VehicleID = ?, @p_DiscountAmount = ?,
             @p_AdvanceAmount = ?, @p_PaymentMethod = ?, @p_UserID = ?, @p_BookingID = @id OUTPUT;
        SELECT @id AS BookingID;""", (inquiry_id, vehicle_id, discount, advance, method, user["user_id"]))
    return int(row["BookingID"])


def deliver_vehicle(user, booking_id):
    require_role(user, ADMIN, FINANCE)
    run_procedure(user, "EXEC sp_DeliverVehicle @p_BookingID = ?, @p_UserID = ?", (booking_id, user["user_id"]))


def booking_payments(user, booking_id):
    return fetch_df(user, """
        SELECT p.PaymentID, p.PaymentDate, p.PaymentType, p.PaymentMethod, p.Amount, inv.InvoiceNumber
        FROM Payments p LEFT JOIN Invoices inv ON inv.PaymentID = p.PaymentID
        WHERE p.BookingID = ? ORDER BY p.PaymentDate""", (booking_id,))
