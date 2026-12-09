"""Users, roles, branches and consultant profiles (Administrator only)."""
from services.auth_service import ROLES, hash_password, require_role
from services.database_service import execute, fetch_df, transaction

ADMIN = "Administrator"
SPECIALIZATIONS = ["New Cars", "Used Cars", "Commercial Vehicles", "Car Financing"]
CONSULTANT_STATUSES = ["Available", "Assigned", "Busy", "Completed"]


def list_users(user):
    require_role(user, ADMIN)
    return fetch_df(user, """
        SELECT u.UserID, u.FullName, u.Username, u.Email, u.Phone, r.RoleName, b.BranchName,
               u.IsActive, u.CreatedAt, u.BranchID
        FROM Users u JOIN Roles r ON r.RoleID = u.RoleID
        LEFT JOIN Branches b ON b.BranchID = u.BranchID
        ORDER BY u.UserID""")


def create_user(user, full_name, username, password, email, phone, role_name, branch_id,
                specialization="New Cars", discount_limit=50000):
    """User row (bcrypt hash, never the plain password) + consultant profile for a sales
    consultant, in one transaction."""
    require_role(user, ADMIN)
    if role_name not in ROLES:
        raise ValueError("Unknown role.")
    if len(password) < 8:
        raise ValueError("The password must have at least 8 characters.")
    if role_name != ADMIN and branch_id is None:
        raise ValueError("Choose a branch for this user.")
    with transaction(user) as cur:
        cur.execute("""INSERT INTO Users (FullName, Username, PasswordHash, Email, Phone, RoleID, BranchID)
                       SELECT ?, ?, ?, ?, ?, RoleID, ? FROM Roles WHERE RoleName = ?;
                       SELECT CAST(SCOPE_IDENTITY() AS INT);""",
                    full_name.strip(), username.strip().lower(), hash_password(password), email.strip(),
                    phone.strip() or None, branch_id, role_name)
        cur.nextset()
        new_id = cur.fetchone()[0]
        if role_name == "Sales Consultant":
            cur.execute("INSERT INTO Sales_Consultants (UserID, Specialization, DiscountLimit) VALUES (?, ?, ?)",
                        new_id, specialization, discount_limit)
    return new_id


def update_user(user, user_id, role_name, branch_id, is_active):
    require_role(user, ADMIN)
    if user_id == user["user_id"] and not is_active:
        raise ValueError("You cannot deactivate your own account.")
    with transaction(user) as cur:
        cur.execute("""SELECT r.RoleName FROM Users u JOIN Roles r ON r.RoleID = u.RoleID WHERE u.UserID = ?""", user_id)
        old_role = cur.fetchone()[0]
        if old_role == "Sales Consultant" and role_name != old_role:
            raise ValueError("A sales consultant keeps their lead history. Deactivate the account instead.")
        cur.execute("""UPDATE Users SET RoleID = (SELECT RoleID FROM Roles WHERE RoleName = ?), BranchID = ?, IsActive = ?
                       WHERE UserID = ?""", role_name, branch_id, 1 if is_active else 0, user_id)
        if role_name == "Sales Consultant" and old_role != role_name:
            cur.execute("INSERT INTO Sales_Consultants (UserID, Specialization) VALUES (?, 'New Cars')", user_id)


def reset_password(user, user_id, new_password):
    require_role(user, ADMIN)
    if len(new_password) < 8:
        raise ValueError("The password must have at least 8 characters.")
    execute(user, "UPDATE Users SET PasswordHash = ? WHERE UserID = ?", (hash_password(new_password), user_id))


# Branches
def list_branches(user):
    return fetch_df(user, "SELECT BranchID, BranchName, City, Address, Phone, MonthlyBudget, IsActive FROM Branches ORDER BY BranchID")


def add_branch(user, name, city, address, phone, budget):
    require_role(user, ADMIN)
    execute(user, "INSERT INTO Branches (BranchName, City, Address, Phone, MonthlyBudget) VALUES (?, ?, ?, ?, ?)",
            (name.strip(), city.strip(), address.strip() or None, phone.strip() or None, budget))


def update_branch(user, branch_id, phone, budget, is_active):
    require_role(user, ADMIN)
    execute(user, "UPDATE Branches SET Phone = ?, MonthlyBudget = ?, IsActive = ? WHERE BranchID = ?",
            (phone.strip() or None, budget, 1 if is_active else 0, branch_id))


# Consultants
def consultants(user):
    require_role(user, ADMIN)
    return fetch_df(user, """
        SELECT sc.ConsultantID, u.FullName, b.BranchName, sc.Specialization, sc.ConsultantStatus, sc.DiscountLimit,
               sc.HireDate, u.IsActive,
               (SELECT COUNT(*) FROM Inquiries i WHERE i.ConsultantID = sc.ConsultantID
                AND i.InquiryStatus NOT IN ('Booked', 'Delivered', 'Lost')) AS ActiveLeads,
               (SELECT COUNT(*) FROM Inquiries i WHERE i.ConsultantID = sc.ConsultantID) AS TotalLeads,
               (SELECT COUNT(*) FROM Bookings bk JOIN Inquiries i ON i.InquiryID = bk.InquiryID
                WHERE i.ConsultantID = sc.ConsultantID AND bk.BookingStatus <> 'Cancelled') AS Bookings
        FROM Sales_Consultants sc
        JOIN Users u ON u.UserID = sc.UserID
        LEFT JOIN Branches b ON b.BranchID = u.BranchID
        ORDER BY sc.ConsultantID""")


def update_consultant(user, consultant_id, specialization, discount_limit):
    """The status (Available / Assigned / Busy) is kept up to date by the inquiry trigger."""
    require_role(user, ADMIN)
    execute(user, "UPDATE Sales_Consultants SET Specialization = ?, DiscountLimit = ? WHERE ConsultantID = ?",
            (specialization, discount_limit, consultant_id))


def consultant_activities(user, consultant_id):
    require_role(user, ADMIN)
    return fetch_df(user, """SELECT ca.ActivityDate, ca.ActivityType, ca.InquiryID, c.FullName AS CustomerName, ca.Notes
                             FROM Consultant_Activities ca
                             JOIN Inquiries i ON i.InquiryID = ca.InquiryID
                             JOIN Customers c ON c.CustomerID = i.CustomerID
                             WHERE ca.ConsultantID = ? ORDER BY ca.ActivityDate DESC""", (consultant_id,))


def audit_logs(user, table_name=None, action=None, date_from=None, date_to=None):
    require_role(user, ADMIN)
    sql = """SELECT a.AuditID, a.LogDate, u.Username, a.ActionType, a.TableName, a.RecordID, a.OldValues, a.NewValues
             FROM Audit_Logs a LEFT JOIN Users u ON u.UserID = a.UserID
             WHERE CAST(a.LogDate AS DATE) BETWEEN ? AND ?"""
    params = [date_from, date_to]
    if table_name:
        sql += " AND a.TableName = ?"
        params.append(table_name)
    if action:
        sql += " AND a.ActionType = ?"
        params.append(action)
    return fetch_df(user, sql + " ORDER BY a.AuditID DESC", params)
