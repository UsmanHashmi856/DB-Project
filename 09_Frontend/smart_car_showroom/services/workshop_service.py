"""Workshops and service jobs."""
from services.auth_service import require_role
from services.database_service import execute, fetch_df, fetch_one, run_procedure, transaction

ADMIN, WORKSHOP = "Administrator", "Workshop Manager"
PRIORITIES = ["Normal", "Urgent", "Warranty"]
JOB_STATUSES = ["Pending", "Assigned", "In Progress", "Completed", "Cancelled"]


def _branch(user):
    # a workshop manager works only with the workshops of their own branch
    return user["branch_id"] if user["role"] == WORKSHOP else None


def workshops(user):
    sql = """SELECT w.WorkshopID, w.WorkshopName, w.BranchID, w.BayCapacity, w.Phone, w.IsActive,
                    (SELECT COUNT(*) FROM Service_Jobs sj
                     WHERE sj.WorkshopID = w.WorkshopID AND sj.JobStatus IN ('Assigned', 'In Progress')) AS ActiveJobs
             FROM Workshops w"""
    params = []
    if _branch(user):
        sql += " WHERE w.BranchID = ?"
        params.append(_branch(user))
    df = fetch_df(user, sql + " ORDER BY w.WorkshopID", params)
    if not df.empty:
        df["FreeBays"] = df["BayCapacity"] - df["ActiveJobs"]
        df["UsedPercent"] = (df["ActiveJobs"] * 100 / df["BayCapacity"]).round(0)
    return df


def register_workshop(user, branch_id, name, bay_capacity, phone):
    require_role(user, ADMIN)
    execute(user, "INSERT INTO Workshops (BranchID, WorkshopName, BayCapacity, Phone) VALUES (?, ?, ?, ?)",
            (branch_id, name.strip(), bay_capacity, phone.strip() or None))


def update_workshop(user, workshop_id, bay_capacity, is_active):
    require_role(user, ADMIN)
    execute(user, "UPDATE Workshops SET BayCapacity = ?, IsActive = ? WHERE WorkshopID = ?",
            (bay_capacity, 1 if is_active else 0, workshop_id))


def service_jobs(user, status=None, priority=None):
    sql = """SELECT ServiceJobID, CreatedAt, DueDate, CustomerName, CustomerPhone, Vehicle, JobDescription,
                    JobPriority, JobStatus, WorkshopName, PartsCost, ServiceCharge, IsOverdue, CompletedAt, WorkshopID
             FROM Workshop_Job_View WHERE 1 = 1"""
    params = []
    if _branch(user):
        # pending jobs have no workshop yet, so they are shown to every workshop manager
        sql += " AND (BranchID = ? OR WorkshopID IS NULL)"
        params.append(_branch(user))
    if status:
        sql += " AND JobStatus = ?"
        params.append(status)
    if priority:
        sql += " AND JobPriority = ?"
        params.append(priority)
    return fetch_df(user, sql + """ ORDER BY CASE JobPriority WHEN 'Urgent' THEN 1 WHEN 'Warranty' THEN 2 ELSE 3 END,
                                    ServiceJobID DESC""", params)


def sold_cars(user):
    """Cars sold by the showroom (for warranty / after-sales service). The workshop role
    cannot read bookings, so the manager picks the car or types a registration number."""
    return fetch_df(user, """
        SELECT vb.VehicleID, vb.Make + ' ' + vb.ModelName + ' (' + vb.VIN + ')' AS Label
        FROM Vehicle_Basic_View vb
        WHERE vb.VehicleStatus IN ('Sold', 'Delivered')
        ORDER BY vb.VehicleID""")


def create_job(user, customer_id, vehicle_id, reg_no, description, priority, due_date, workshop_id):
    require_role(user, ADMIN, WORKSHOP)
    if not description.strip():
        raise ValueError("Job description is required.")
    if vehicle_id is None and not (reg_no or "").strip():
        raise ValueError("Choose the car or type its registration number.")
    with transaction(user) as cur:
        status = "Pending"
        if workshop_id:
            _check_capacity(cur, workshop_id)
            status = "Assigned"
        cur.execute("""INSERT INTO Service_Jobs (WorkshopID, CustomerID, VehicleID, VehicleRegNo, JobDescription,
                                                 JobPriority, JobStatus, DueDate)
                       VALUES (?, ?, ?, ?, ?, ?, ?, ?);
                       SELECT CAST(SCOPE_IDENTITY() AS INT);""",
                    workshop_id, customer_id, vehicle_id, (reg_no or "").strip().upper() or None,
                    description.strip(), priority, status, due_date)
        cur.nextset()
        return cur.fetchone()[0]


def _check_capacity(cur, workshop_id):
    cur.execute("""SELECT w.BayCapacity, w.IsActive,
                          (SELECT COUNT(*) FROM Service_Jobs sj WITH (UPDLOCK, HOLDLOCK)
                           WHERE sj.WorkshopID = w.WorkshopID AND sj.JobStatus IN ('Assigned', 'In Progress')) AS ActiveJobs
                   FROM Workshops w WHERE w.WorkshopID = ?""", workshop_id)
    row = cur.fetchone()
    if row is None or not row.IsActive:
        raise ValueError("This workshop is not active.")
    if row.ActiveJobs >= row.BayCapacity:
        raise ValueError(f"All {row.BayCapacity} service bays of this workshop are busy.")


def assign_job(user, job_id, workshop_id):
    require_role(user, ADMIN, WORKSHOP)
    with transaction(user) as cur:
        _check_capacity(cur, workshop_id)
        cur.execute("""UPDATE Service_Jobs SET WorkshopID = ?, JobStatus = 'Assigned'
                       WHERE ServiceJobID = ? AND JobStatus = 'Pending'""", workshop_id, job_id)
        if cur.rowcount == 0:
            raise ValueError("Only a pending job can be assigned.")


def issue_parts(user, job_id, stock_id, quantity):
    """sp_IssueParts locks the stock row; the trigger reduces the stock and refuses negative stock."""
    require_role(user, ADMIN, WORKSHOP)
    run_procedure(user, "EXEC sp_IssueParts @p_ServiceJobID = ?, @p_StockID = ?, @p_Quantity = ?, @p_UserID = ?",
                  (job_id, stock_id, quantity, user["user_id"]))


def complete_job(user, job_id, service_charge):
    require_role(user, ADMIN, WORKSHOP)
    run_procedure(user, "EXEC sp_CompleteServiceJob @p_ServiceJobID = ?, @p_ServiceCharge = ?, @p_UserID = ?",
                  (job_id, service_charge, user["user_id"]))


def cancel_job(user, job_id):
    require_role(user, ADMIN, WORKSHOP)
    if execute(user, """UPDATE Service_Jobs SET JobStatus = 'Cancelled'
                        WHERE ServiceJobID = ? AND JobStatus NOT IN ('Completed', 'Cancelled')""", (job_id,)) == 0:
        raise ValueError("This job is already closed.")


def job_parts(user, job_id):
    return fetch_df(user, """SELECT t.TransactionDate, p.PartName, t.Quantity, p.UnitPrice, t.Quantity * p.UnitPrice AS Cost
                             FROM Inventory_Transactions t
                             JOIN Part_Stock ps ON ps.StockID = t.StockID
                             JOIN Parts p ON p.PartID = ps.PartID
                             WHERE t.ServiceJobID = ? AND t.TransactionType = 'Issue'""", (job_id,))


def branch_stock(user):
    sql = """SELECT ps.StockID, p.PartName + ' (' + p.PartNumber + ')' AS Part, ps.Quantity, ps.ReorderLevel, ps.BranchID
             FROM Part_Stock ps JOIN Parts p ON p.PartID = ps.PartID"""
    params = []
    if _branch(user):
        sql += " WHERE ps.BranchID = ?"
        params.append(_branch(user))
    return fetch_df(user, sql + " ORDER BY p.PartName", params)
