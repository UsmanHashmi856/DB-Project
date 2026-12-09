"""Approval workflow: discounts, vehicle transfers, refunds and procurement."""
from services.auth_service import require_role
from services.database_service import fetch_df, run_procedure

ADMIN, SALES, WORKSHOP, INVENTORY, FINANCE = (
    "Administrator", "Sales Consultant", "Workshop Manager", "Inventory Manager", "Finance Officer")

# which request types each role may submit, and which it may decide
CAN_SUBMIT = {
    ADMIN: ["Discount", "Vehicle Transfer", "Refund", "Procurement"],
    SALES: ["Discount"],
    INVENTORY: ["Vehicle Transfer", "Procurement"],
    WORKSHOP: ["Procurement"],
    FINANCE: ["Refund"],
}
CAN_DECIDE = {
    ADMIN: ["Discount", "Vehicle Transfer", "Refund", "Procurement"],
    FINANCE: ["Refund", "Procurement"],
}


def submit_request(user, request_type, booking_id=None, vehicle_id=None, to_branch_id=None,
                   stock_id=None, quantity=None, amount=None, reason=""):
    if request_type not in CAN_SUBMIT.get(user["role"], []):
        raise PermissionError(f"Your role cannot submit a {request_type} request.")
    row = run_procedure(user, """
        DECLARE @id INT;
        EXEC sp_SubmitApproval @p_RequestType = ?, @p_RequestedBy = ?, @p_BookingID = ?, @p_VehicleID = ?,
             @p_ToBranchID = ?, @p_StockID = ?, @p_Quantity = ?, @p_Amount = ?, @p_Reason = ?,
             @p_RequestID = @id OUTPUT;
        SELECT @id AS RequestID;""",
        (request_type, user["user_id"], booking_id, vehicle_id, to_branch_id, stock_id, quantity, amount, reason or None))
    return int(row["RequestID"])


def decide(user, request_id, decision, remarks):
    """App check first; sp_ProcessApproval checks the approver's role again inside the database."""
    require_role(user, ADMIN, FINANCE)
    if decision not in ("Approved", "Rejected"):
        raise ValueError("Decision must be Approved or Rejected.")
    run_procedure(user, "EXEC sp_ProcessApproval @p_RequestID = ?, @p_ApproverID = ?, @p_Decision = ?, @p_Remarks = ?",
                  (request_id, user["user_id"], decision, remarks or None))


def pending_requests(user):
    require_role(user, ADMIN, FINANCE)
    types = CAN_DECIDE[user["role"]]
    marks = ", ".join("?" for _ in types)
    return fetch_df(user, f"""
        SELECT w.RequestID, w.RequestType, w.RequestDate, w.RequestedBy, ar.BookingID, ar.VehicleID,
               ar.ToBranchID, ar.StockID, ar.Quantity, ar.Amount, ar.Reason,
               DATEDIFF(HOUR, w.RequestDate, GETDATE()) AS HoursWaiting
        FROM Approval_Workflow_View w
        JOIN Approval_Requests ar ON ar.RequestID = w.RequestID
        WHERE w.RequestStatus = 'Pending' AND w.RequestType IN ({marks})
        ORDER BY w.RequestDate""", types)


def all_requests(user, status=None):
    require_role(user, ADMIN, FINANCE)
    sql = """SELECT RequestID, RequestType, RequestStatus, RequestDate, RequestedBy, Amount, Reason,
                    DecidedBy, DecisionDate, Remarks, HoursToDecide
             FROM Approval_Workflow_View"""
    params = []
    if status:
        sql += " WHERE RequestStatus = ?"
        params.append(status)
    return fetch_df(user, sql + " ORDER BY RequestID DESC", params)


def my_requests(user):
    return fetch_df(user, """
        SELECT RequestID, RequestType, RequestStatus, RequestDate, BookingID, VehicleID, ToBranchID,
               StockID, Quantity, Amount, Reason
        FROM Approval_Requests WHERE RequestedBy = ? ORDER BY RequestID DESC""", (user["user_id"],))


def history(user, request_id):
    require_role(user, ADMIN)
    return fetch_df(user, """SELECT h.ActionDate, h.Action, u.FullName AS ActionBy, h.Remarks
                             FROM Approval_History h JOIN Users u ON u.UserID = h.ActionBy
                             WHERE h.RequestID = ? ORDER BY h.ActionDate""", (request_id,))
