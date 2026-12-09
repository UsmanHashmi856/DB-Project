"""Payments, invoices and expenses (Finance)."""
from services.auth_service import require_role
from services.database_service import execute, fetch_df, fetch_one, run_procedure

ADMIN, FINANCE = "Administrator", "Finance Officer"
PAYMENT_TYPES = ["Advance", "Remaining", "Full"]
EXPENSE_CATEGORIES = ["Procurement", "Transport", "Commission", "Workshop", "Utilities", "Other"]


def record_payment(user, booking_id, amount, payment_type, method, bank_name, reference_no):
    """sp_RecordPayment locks the booking, checks the balance, inserts the payment (the trigger
    audits it and marks the car Sold when fully paid) and creates the invoice."""
    require_role(user, ADMIN, FINANCE)
    if amount <= 0:
        raise ValueError("Amount must be more than 0.")
    row = run_procedure(user, """
        DECLARE @inv VARCHAR(25);
        EXEC sp_RecordPayment @p_BookingID = ?, @p_Amount = ?, @p_PaymentType = ?, @p_PaymentMethod = ?,
             @p_BankName = ?, @p_ReferenceNo = ?, @p_UserID = ?, @p_InvoiceNumber = @inv OUTPUT;
        SELECT @inv AS InvoiceNumber;""",
        (booking_id, amount, payment_type, method, bank_name or None, reference_no or None, user["user_id"]))
    return row["InvoiceNumber"]


def list_payments(user, date_from, date_to, payment_type=None):
    sql = """SELECT p.PaymentID, p.PaymentDate, p.BookingID, c.FullName AS CustomerName, p.PaymentType,
                    p.PaymentMethod, p.BankName, p.ReferenceNo, p.Amount, inv.InvoiceNumber
             FROM Payments p
             JOIN Bookings bk ON bk.BookingID = p.BookingID
             JOIN Inquiries i ON i.InquiryID = bk.InquiryID
             JOIN Customers c ON c.CustomerID = i.CustomerID
             LEFT JOIN Invoices inv ON inv.PaymentID = p.PaymentID
             WHERE CAST(p.PaymentDate AS DATE) BETWEEN ? AND ?"""
    params = [date_from, date_to]
    if payment_type:
        sql += " AND p.PaymentType = ?"
        params.append(payment_type)
    return fetch_df(user, sql + " ORDER BY p.PaymentDate DESC", params)


def list_invoices(user, text=""):
    like = f"%{text.strip()}%"
    return fetch_df(user, """
        SELECT inv.InvoiceID, inv.InvoiceNumber, inv.InvoiceDate, p.PaymentID, p.BookingID,
               c.FullName AS CustomerName, p.PaymentType, p.PaymentMethod, p.Amount
        FROM Invoices inv
        JOIN Payments p ON p.PaymentID = inv.PaymentID
        JOIN Bookings bk ON bk.BookingID = p.BookingID
        JOIN Inquiries i ON i.InquiryID = bk.InquiryID
        JOIN Customers c ON c.CustomerID = i.CustomerID
        WHERE inv.InvoiceNumber LIKE ? OR c.FullName LIKE ?
        ORDER BY inv.InvoiceID DESC""", (like, like))


def invoice_details(user, invoice_id):
    return fetch_one(user, """
        SELECT inv.InvoiceNumber, inv.InvoiceDate, c.FullName AS CustomerName, c.CNIC, c.Phone,
               c.Address, c.City, vb.Make + ' ' + vb.ModelName + ' ' + vb.Variant AS Car, vb.VIN,
               vb.Colour, br.BranchName, bk.BookingID, bk.SalePrice, bk.DiscountAmount,
               p.PaymentType, p.PaymentMethod, p.BankName, p.ReferenceNo, p.Amount,
               dbo.fn_BookingBalance(bk.BookingID) AS Balance
        FROM Invoices inv
        JOIN Payments p ON p.PaymentID = inv.PaymentID
        JOIN Bookings bk ON bk.BookingID = p.BookingID
        JOIN Vehicle_Basic_View vb ON vb.VehicleID = bk.VehicleID
        JOIN Branches br ON br.BranchID = vb.BranchID
        JOIN Inquiries i ON i.InquiryID = bk.InquiryID
        JOIN Customers c ON c.CustomerID = i.CustomerID
        WHERE inv.InvoiceID = ?""", (invoice_id,))


def list_expenses(user, date_from, date_to, branch_id=None):
    sql = """SELECT e.ExpenseID, e.ExpenseDate, b.BranchName, e.Category, e.Amount, e.Description
             FROM Expenses e JOIN Branches b ON b.BranchID = e.BranchID
             WHERE e.ExpenseDate BETWEEN ? AND ?"""
    params = [date_from, date_to]
    if branch_id:
        sql += " AND e.BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " ORDER BY e.ExpenseDate DESC", params)


def add_expense(user, branch_id, category, amount, expense_date, description):
    require_role(user, ADMIN, FINANCE)
    if amount <= 0:
        raise ValueError("Amount must be more than 0.")
    execute(user, """INSERT INTO Expenses (BranchID, Category, Amount, ExpenseDate, Description)
                     VALUES (?, ?, ?, ?, ?)""", (branch_id, category, amount, expense_date, description or None))
