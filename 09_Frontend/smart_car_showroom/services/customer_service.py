"""Customers, inquiries, consultant activities and test drives."""
from services.auth_service import require_role
from services.database_service import insert_and_get_id, execute, fetch_df, fetch_one, run_procedure, transaction

ADMIN, SALES = "Administrator", "Sales Consultant"
INQUIRY_STATUSES = ["New", "Contacted", "Test Drive", "Negotiation", "Booked", "Delivered", "Lost"]
INQUIRY_TYPES = ["Test Drive", "Purchase", "Trade-In", "Service Appointment"]
INQUIRY_SOURCES = ["Website", "Mobile App", "Call Centre", "Walk-in"]
PRIORITIES = ["Hot", "Warm", "Cold"]
ACTIVITY_TYPES = ["Call", "Visit", "Follow Up", "Negotiation", "Closed"]


# Customers
def search_customers(user, text=""):
    like = f"%{text.strip()}%"
    return fetch_df(user, """
        SELECT CustomerID, FullName, CNIC, Phone, Email, City, Address, RegisteredAt
        FROM Customers
        WHERE FullName LIKE ? OR Phone LIKE ? OR CNIC LIKE ?
        ORDER BY CustomerID DESC""", (like, like, like))


def add_customer(user, full_name, cnic, phone, email, address, city):
    require_role(user, ADMIN, SALES)
    if not full_name.strip() or not cnic.strip() or not phone.strip():
        raise ValueError("Name, CNIC and phone are required.")
    new_id = insert_and_get_id(user, """
        INSERT INTO Customers (FullName, CNIC, Phone, Email, Address, City)
        VALUES (?, ?, ?, ?, ?, ?)""",
        (full_name.strip(), cnic.strip(), phone.strip(), email.strip() or None,
         address.strip() or None, city.strip() or None))
    return new_id


def update_customer(user, customer_id, full_name, phone, email, address, city):
    require_role(user, ADMIN, SALES)
    if not full_name.strip() or not phone.strip():
        raise ValueError("Name and phone are required.")
    return execute(user, """
        UPDATE Customers
        SET FullName = ?, Phone = ?, Email = ?, Address = ?, City = ?
        WHERE CustomerID = ?""",
        (full_name.strip(), phone.strip(), email.strip() or None, address.strip() or None,
         city.strip() or None, customer_id))


# Inquiries
def list_inquiries(user, status=None, branch_id=None):
    """Sales consultants only see their own leads (scoping); admin sees all."""
    sql = """SELECT InquiryID, InquiryDate, CustomerName, CustomerPhone, InterestedModel, InquiryType,
                    InquirySource, Priority, InquiryStatus, BranchName, ConsultantName, LastActivity, DaysOpen
             FROM Consultant_Lead_View WHERE 1 = 1"""
    params = []
    if user["role"] == SALES:
        sql += " AND ConsultantID = ?"
        params.append(user["consultant_id"])
    if status:
        sql += " AND InquiryStatus = ?"
        params.append(status)
    if branch_id:
        sql += " AND BranchID = ?"
        params.append(branch_id)
    return fetch_df(user, sql + " ORDER BY InquiryID DESC", params)


def register_inquiry(user, customer_id, branch_id, car_model_id, inquiry_type, source, priority, notes):
    """A consultant's new inquiry is given to that consultant (the trigger writes the
    'Assigned' history row). The admin can leave it open and assign it afterwards."""
    require_role(user, ADMIN, SALES)
    consultant_id = None
    if user["role"] == SALES:
        consultant_id = user["consultant_id"]
        branch_id = user["branch_id"]
    new_id = insert_and_get_id(user, """
        INSERT INTO Inquiries (CustomerID, BranchID, CarModelID, ConsultantID, InquiryType, InquirySource, Priority, Notes)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)""",
        (customer_id, branch_id, car_model_id, consultant_id, inquiry_type, source, priority, notes or None))
    return new_id


def _check_own_inquiry(user, inquiry_id):
    if user["role"] == SALES:
        owner = fetch_one(user, "SELECT ConsultantID FROM Inquiries WHERE InquiryID = ?", (inquiry_id,))
        if owner is None or owner["ConsultantID"] != user["consultant_id"]:
            raise PermissionError("You can only change your own inquiries.")


def update_inquiry_status(user, inquiry_id, new_status, notes):
    """Booked and Delivered are set by the booking triggers, not by hand."""
    require_role(user, ADMIN, SALES)
    _check_own_inquiry(user, inquiry_id)
    if new_status in ("Booked", "Delivered"):
        raise ValueError("Booked and Delivered are set automatically by a booking / delivery.")
    activity = {"Contacted": "Call", "Test Drive": "Test Drive", "Negotiation": "Negotiation", "Lost": "Closed"}.get(new_status, "Follow Up")
    with transaction(user) as cur:
        cur.execute("""SELECT InquiryStatus, ConsultantID FROM Inquiries WITH (UPDLOCK, ROWLOCK)
                       WHERE InquiryID = ?""", inquiry_id)
        row = cur.fetchone()
        if row is None:
            raise ValueError("Inquiry not found.")
        if row.InquiryStatus in ("Booked", "Delivered", "Lost"):
            raise ValueError(f"This inquiry is already {row.InquiryStatus} and cannot be changed.")
        cur.execute("UPDATE Inquiries SET InquiryStatus = ? WHERE InquiryID = ?", new_status, inquiry_id)
        if row.ConsultantID is not None:
            cur.execute("""INSERT INTO Consultant_Activities (ConsultantID, InquiryID, ActivityType, Notes)
                           VALUES (?, ?, ?, ?)""", row.ConsultantID, inquiry_id, activity,
                        notes or f"Status changed to {new_status}")


def assign_consultant(user, inquiry_id, consultant_id=None):
    """sp_AssignConsultant picks the least busy consultant of the branch when none is chosen."""
    require_role(user, ADMIN)
    row = run_procedure(user, """
        DECLARE @assigned INT;
        EXEC sp_AssignConsultant @p_InquiryID = ?, @p_ConsultantID = ?, @p_UserID = ?,
             @p_AssignedConsultantID = @assigned OUTPUT;
        SELECT @assigned AS ConsultantID;""", (inquiry_id, consultant_id, user["user_id"]))
    return row["ConsultantID"]


def add_activity(user, inquiry_id, activity_type, notes):
    require_role(user, ADMIN, SALES)
    _check_own_inquiry(user, inquiry_id)
    row = fetch_one(user, "SELECT ConsultantID FROM Inquiries WHERE InquiryID = ?", (inquiry_id,))
    if row is None or row["ConsultantID"] is None:
        raise ValueError("Assign a consultant to this inquiry first.")
    execute(user, """INSERT INTO Consultant_Activities (ConsultantID, InquiryID, ActivityType, Notes)
                     VALUES (?, ?, ?, ?)""", (int(row["ConsultantID"]), inquiry_id, activity_type, notes or None))


def inquiry_activities(user, inquiry_id):
    return fetch_df(user, """SELECT ActivityID, ActivityType, ActivityDate, Notes
                             FROM Consultant_Activities WHERE InquiryID = ? ORDER BY ActivityDate DESC""", (inquiry_id,))


# Test drives
def list_test_drives(user):
    sql = """SELECT td.TestDriveID, td.InquiryID, c.FullName AS CustomerName, vb.Make + ' ' + vb.ModelName AS Car,
                    vb.VIN, td.ScheduledAt, td.TestDriveStatus, td.Feedback
             FROM Test_Drives td
             JOIN Inquiries i ON i.InquiryID = td.InquiryID
             JOIN Customers c ON c.CustomerID = i.CustomerID
             JOIN Vehicle_Basic_View vb ON vb.VehicleID = td.VehicleID"""
    params = []
    if user["role"] == SALES:
        sql += " WHERE i.ConsultantID = ?"
        params.append(user["consultant_id"])
    return fetch_df(user, sql + " ORDER BY td.ScheduledAt DESC", params)


def schedule_test_drive(user, inquiry_id, vehicle_id, scheduled_at):
    """Test drive + inquiry status + activity row in one transaction."""
    require_role(user, ADMIN, SALES)
    _check_own_inquiry(user, inquiry_id)
    with transaction(user) as cur:
        cur.execute("SELECT InquiryStatus, ConsultantID FROM Inquiries WITH (UPDLOCK) WHERE InquiryID = ?", inquiry_id)
        inq = cur.fetchone()
        if inq is None or inq.InquiryStatus in ("Booked", "Delivered", "Lost"):
            raise ValueError("A test drive can only be added to an open inquiry.")
        cur.execute("SELECT VehicleStatus FROM Vehicle_Basic_View WHERE VehicleID = ?", vehicle_id)
        car = cur.fetchone()
        if car is None or car.VehicleStatus != "Available":
            raise ValueError("Only an available car can be used for a test drive.")
        cur.execute("""INSERT INTO Test_Drives (InquiryID, VehicleID, ScheduledAt) VALUES (?, ?, ?)""",
                    inquiry_id, vehicle_id, scheduled_at)
        cur.execute("UPDATE Inquiries SET InquiryStatus = 'Test Drive' WHERE InquiryID = ? AND InquiryStatus IN ('New', 'Contacted')", inquiry_id)
        if inq.ConsultantID is not None:
            cur.execute("""INSERT INTO Consultant_Activities (ConsultantID, InquiryID, ActivityType, Notes)
                           VALUES (?, ?, 'Test Drive', ?)""", inq.ConsultantID, inquiry_id, f"Test drive scheduled for {scheduled_at:%d %b %Y %H:%M}")


def update_test_drive(user, test_drive_id, status, feedback):
    require_role(user, ADMIN, SALES)
    row = fetch_one(user, "SELECT InquiryID FROM Test_Drives WHERE TestDriveID = ?", (test_drive_id,))
    if row is None:
        raise ValueError("Test drive not found.")
    _check_own_inquiry(user, int(row["InquiryID"]))
    execute(user, "UPDATE Test_Drives SET TestDriveStatus = ?, Feedback = ? WHERE TestDriveID = ?",
            (status, feedback or None, test_drive_id))
