"""Integration tests. Each test stores what really happened in
`actual`, which tools/make_test_table.py puts into the test-case table."""
import threading

import pytest
from streamlit.testing.v1 import AppTest

from config.database import get_connection
from conftest import APP_DIR, new_cnic, new_phone, new_vin
from services import (approval_service as aps, booking_service as bs, customer_service as cs,
                      inventory_service as inv, payment_service as ps, user_service as us,
                      workshop_service as ws)
from services.auth_service import login
from services.database_service import DatabaseError, fetch_one, fetch_value


# Helpers
def make_customer(user):
    return cs.add_customer(user, "Test Customer", new_cnic(), new_phone(), "", "", "Lahore")


def make_inquiry(user, branch_id=1):
    cid = make_customer(user)
    return cs.register_inquiry(user, cid, branch_id, None, "Purchase", "Walk-in", "Hot", "pytest")


def make_car(admin, branch_id=1, price=5_000_000):
    model_id = int(fetch_value(admin, "SELECT MIN(CarModelID) FROM Car_Models"))
    return inv.add_vehicle(admin, model_id, branch_id, new_vin(), "White", 2026, 0, price - 500_000, price, "New", 0)


def vehicle_status(admin, vehicle_id):
    return fetch_value(admin, "SELECT VehicleStatus FROM Vehicles WHERE VehicleID = ?", (vehicle_id,))


def run_page(script_body, user):
    at = AppTest.from_string(f"import sys; sys.path.insert(0, {APP_DIR!r})\n" + script_body, default_timeout=60)
    if user is not None:
        at.session_state["user"] = user
    return at.run()


# Authentication
def test_auth_valid_login(record_property):
    user = login("admin", "Admin@123")
    record_property("actual", f"logged in as {user['full_name']}, role {user['role']}")
    assert user["role"] == "Administrator"


def test_auth_invalid_login(record_property):
    wrong_pw = login("admin", "wrong-password")
    no_user = login("nobody", "Admin@123")
    record_property("actual", f"wrong password -> {wrong_pw}, unknown user -> {no_user}")
    assert wrong_pw is None and no_user is None


def test_auth_login_page_message(record_property):
    at = AppTest.from_file(f"{APP_DIR}/app.py", default_timeout=60).run()
    at.text_input[0].input("admin")
    at.text_input[1].input("bad")
    at.button[0].click().run()
    record_property("actual", f"page shows: {at.error[0].value}")
    assert at.error[0].value == "Invalid username or password." and "user" not in at.session_state


def test_auth_logout(record_property, users):
    at = AppTest.from_file(f"{APP_DIR}/app.py", default_timeout=60)
    at.session_state["user"] = users["admin"]
    at.run()
    logged_in = "user" in at.session_state
    at.sidebar.button[0].click().run()
    record_property("actual", f"before: logged in={logged_in}; after Log out: logged in={'user' in at.session_state}, login form shown={len(at.text_input) == 2}")
    assert logged_in and "user" not in at.session_state


def test_auth_unauthorized_page(record_property, users):
    at = run_page("from modules.authentication import guard\nfrom modules.users import users_page\n"
                  "guard(users_page, ('Administrator',))()\n", users["sales"])
    record_property("actual", f"page shows: {at.error[0].value}")
    assert "Unauthorized" in at.error[0].value


def test_auth_backend_check(record_property, users):
    with pytest.raises(PermissionError) as err:
        us.create_user(users["sales"], "X", "x.user", "Password1", "x@x.com", "", "Administrator", None)
    record_property("actual", f"PermissionError: {err.value}")


def test_auth_password_hash_and_inactive(record_property, users):
    name = "pytest." + new_phone()[-6:]
    uid = us.create_user(users["admin"], "Pytest User", name, "Secret#123", f"{name}@test.pk", "", "Finance Officer", 1)
    stored = fetch_value(users["admin"], "SELECT PasswordHash FROM Users WHERE UserID = ?", (uid,))
    ok_before = login(name, "Secret#123") is not None
    us.update_user(users["admin"], uid, "Finance Officer", 1, False)
    ok_after = login(name, "Secret#123") is not None
    record_property("actual", f"stored hash starts {stored[:7]}...; login active={ok_before}, after deactivation={ok_after}")
    assert stored.startswith("$2b$") and ok_before and not ok_after


# Customers and inquiries
def test_customer_add(record_property, users):
    cid = make_customer(users["sales"])
    row = fetch_one(users["sales"], "SELECT FullName, City FROM Customers WHERE CustomerID = ?", (cid,))
    record_property("actual", f"CustomerID {cid} saved ({row['FullName']}, {row['City']})")
    assert row is not None


def test_customer_edit(record_property, users):
    cid = make_customer(users["sales"])
    cs.update_customer(users["sales"], cid, "Edited Name", new_phone(), "e@x.pk", "Street 1", "Karachi")
    row = fetch_one(users["sales"], "SELECT FullName, City FROM Customers WHERE CustomerID = ?", (cid,))
    record_property("actual", f"now {row['FullName']}, {row['City']}")
    assert row["FullName"] == "Edited Name" and row["City"] == "Karachi"


def test_customer_duplicate_cnic(record_property, users):
    cnic = new_cnic()
    cs.add_customer(users["sales"], "First", cnic, new_phone(), "", "", "")
    with pytest.raises(DatabaseError) as err:
        cs.add_customer(users["sales"], "Second", cnic, new_phone(), "", "", "")
    record_property("actual", str(err.value))


def test_inquiry_register(record_property, users):
    iid = make_inquiry(users["sales"])
    row = fetch_one(users["admin"], """SELECT i.InquiryStatus, i.ConsultantID,
                                       (SELECT COUNT(*) FROM Consultant_Activities a WHERE a.InquiryID = i.InquiryID AND a.ActivityType = 'Assigned') AS AssignedRows
                                       FROM Inquiries i WHERE InquiryID = ?""", (iid,))
    record_property("actual", f"Inquiry {iid}: status {row['InquiryStatus']}, consultant {row['ConsultantID']}, 'Assigned' history rows {row['AssignedRows']}")
    assert row["ConsultantID"] == users["sales"]["consultant_id"] and row["AssignedRows"] == 1


def test_inquiry_update(record_property, users):
    iid = make_inquiry(users["sales"])
    cs.update_inquiry_status(users["sales"], iid, "Contacted", "called the customer")
    row = fetch_one(users["admin"], "SELECT InquiryStatus FROM Inquiries WHERE InquiryID = ?", (iid,))
    acts = cs.inquiry_activities(users["sales"], iid)
    record_property("actual", f"status {row['InquiryStatus']}, activities {acts['ActivityType'].tolist()}")
    assert row["InquiryStatus"] == "Contacted" and "Call" in acts["ActivityType"].tolist()


def test_inquiry_other_consultant(record_property, users):
    iid = make_inquiry(users["sales"])
    with pytest.raises(PermissionError) as err:
        cs.update_inquiry_status(users["sales2"], iid, "Lost", "")
    record_property("actual", f"PermissionError: {err.value}")


def test_inquiry_assign_consultant(record_property, users):
    # a branch that still has a consultant who is not Busy (earlier tests give many leads to Lahore)
    branch = fetch_value(users["admin"], """SELECT TOP 1 u.BranchID FROM Sales_Consultants sc JOIN Users u ON u.UserID = sc.UserID
                                            WHERE sc.ConsultantStatus <> 'Busy' AND u.IsActive = 1 ORDER BY u.BranchID DESC""")
    iid = make_inquiry(users["admin"], branch_id=int(branch))
    assigned = cs.assign_consultant(users["admin"], iid)
    row = fetch_one(users["admin"], """SELECT u.FullName, sc.ConsultantStatus FROM Sales_Consultants sc
                                       JOIN Users u ON u.UserID = sc.UserID WHERE sc.ConsultantID = ?""", (assigned,))
    record_property("actual", f"assigned to consultant {assigned} ({row['FullName']}), status now {row['ConsultantStatus']}")
    assert assigned is not None


# Inventory
def test_vehicle_add(record_property, users):
    vid = make_car(users["inventory"])
    record_property("actual", f"VehicleID {vid}, status {vehicle_status(users['admin'], vid)}")
    assert vehicle_status(users["admin"], vid) == "Available"


def test_vehicle_duplicate_vin(record_property, users):
    vin = new_vin()
    model_id = int(fetch_value(users["admin"], "SELECT MIN(CarModelID) FROM Car_Models"))
    inv.add_vehicle(users["inventory"], model_id, 1, vin, "Red", 2026, 0, 4e6, 5e6, "New", 0)
    with pytest.raises(DatabaseError) as err:
        inv.add_vehicle(users["inventory"], model_id, 1, vin, "Blue", 2026, 0, 4e6, 5e6, "New", 0)
    record_property("actual", str(err.value))


def test_vehicle_reserve(record_property, users):
    vid = make_car(users["admin"])
    iid = make_inquiry(users["sales"])
    bid = bs.create_booking(users["sales"], iid, vid, 0, 0, "Cash")
    inq = fetch_value(users["admin"], "SELECT InquiryStatus FROM Inquiries WHERE InquiryID = ?", (iid,))
    record_property("actual", f"Booking {bid}; car {vehicle_status(users['admin'], vid)}; inquiry {inq}")
    assert vehicle_status(users["admin"], vid) == "Reserved" and inq == "Booked"


def test_vehicle_reserve_twice(record_property, users):
    vid = make_car(users["admin"])
    bs.create_booking(users["sales"], make_inquiry(users["sales"]), vid, 0, 0, "Cash")
    with pytest.raises(DatabaseError) as err:
        bs.create_booking(users["sales"], make_inquiry(users["sales"]), vid, 0, 0, "Cash")
    record_property("actual", str(err.value))
    assert "not available" in str(err.value)


def test_vehicle_edit_reserved_blocked(record_property, users):
    vid = make_car(users["admin"])
    bs.create_booking(users["sales"], make_inquiry(users["sales"]), vid, 0, 0, "Cash")
    with pytest.raises(ValueError) as err:
        inv.update_vehicle(users["inventory"], vid, "Black", 10, 1.0, "New")
    record_property("actual", str(err.value))


# Finance
def booked_car(users, price=5_000_000, advance=0):
    vid = make_car(users["admin"], price=price)
    bid = bs.create_booking(users["sales"], make_inquiry(users["sales"]), vid, 0, advance, "Cash")
    return vid, bid


def test_payment_record_and_invoice(record_property, users):
    vid, bid = booked_car(users, advance=1_000_000)
    invoice = ps.record_payment(users["finance"], bid, 4_000_000, "Remaining", "Bank Transfer", "HBL", "TRX-1")
    saved = fetch_value(users["finance"], "SELECT COUNT(*) FROM Invoices WHERE InvoiceNumber = ?", (invoice,))
    balance = fetch_value(users["finance"], "SELECT dbo.fn_BookingBalance(?)", (bid,))
    record_property("actual", f"invoice {invoice} saved={saved}; balance {balance:,.0f}; car {vehicle_status(users['admin'], vid)}")
    assert saved == 1 and balance == 0 and vehicle_status(users["admin"], vid) == "Sold"


def test_payment_invoice_page(record_property, users):
    vid, bid = booked_car(users, advance=500_000)
    number = fetch_value(users["finance"], """SELECT inv.InvoiceNumber FROM Invoices inv JOIN Payments p ON p.PaymentID = inv.PaymentID
                                               WHERE p.BookingID = ?""", (bid,))
    at = run_page("from modules.finance import invoices_page\ninvoices_page()\n", users["finance"])
    at.text_input[0].input(number).run()
    shown = at.code[0].value if at.code else ""
    record_property("actual", f"invoice page shows {number}: {number in shown}")
    assert number in shown


def test_payment_overpay(record_property, users):
    vid, bid = booked_car(users)
    with pytest.raises(DatabaseError) as err:
        ps.record_payment(users["finance"], bid, 99_000_000, "Full", "Cash", "", "")
    record_property("actual", str(err.value))


def test_payment_invalid_input(record_property, users):
    vid, bid = booked_car(users)
    with pytest.raises(ValueError) as e1:
        ps.record_payment(users["finance"], bid, 0, "Advance", "Cash", "", "")
    with pytest.raises(DatabaseError) as e2:
        ps.record_payment(users["finance"], bid, 1000, "Advance", "Bank Transfer", "", "")
    record_property("actual", f"amount 0 -> {e1.value} | bank payment without bank -> {e2.value}")


def test_delivery_needs_full_payment(record_property, users):
    vid, bid = booked_car(users, advance=1_000_000)
    with pytest.raises(DatabaseError) as err:
        bs.deliver_vehicle(users["finance"], bid)
    ps.record_payment(users["finance"], bid, 4_000_000, "Remaining", "Cash", "", "")
    bs.deliver_vehicle(users["finance"], bid)
    record_property("actual", f"before full payment: {err.value} | after: car {vehicle_status(users['admin'], vid)}")
    assert vehicle_status(users["admin"], vid) == "Delivered"


# Approvals
def test_approval_submit(record_property, users):
    vid, bid = booked_car(users)
    rid = aps.submit_request(users["sales"], "Discount", booking_id=bid, amount=120_000, reason="loyal customer")
    status = fetch_value(users["admin"], "SELECT RequestStatus FROM Approval_Requests WHERE RequestID = ?", (rid,))
    discount = fetch_value(users["admin"], "SELECT DiscountAmount FROM Bookings WHERE BookingID = ?", (bid,))
    record_property("actual", f"request {rid} {status}; booking discount still {discount:,.0f} (not applied before approval)")
    assert status == "Pending" and discount == 0


def test_approval_approve(record_property, users):
    vid, bid = booked_car(users)
    rid = aps.submit_request(users["sales"], "Discount", booking_id=bid, amount=120_000, reason="pytest")
    aps.decide(users["admin"], rid, "Approved", "ok")
    discount = fetch_value(users["admin"], "SELECT DiscountAmount FROM Bookings WHERE BookingID = ?", (bid,))
    hist = aps.history(users["admin"], rid)["Action"].tolist()
    record_property("actual", f"discount now {discount:,.0f}; history {hist}")
    assert discount == 120_000 and hist == ["Submitted", "Approved"]


def test_approval_reject(record_property, users):
    rid = aps.submit_request(users["inventory"], "Vehicle Transfer", vehicle_id=make_car(users["admin"], branch_id=1),
                             to_branch_id=2, reason="pytest")
    aps.decide(users["admin"], rid, "Rejected", "not needed")
    row = fetch_one(users["admin"], """SELECT ar.RequestStatus, v.BranchID FROM Approval_Requests ar
                                       JOIN Vehicles v ON v.VehicleID = ar.VehicleID WHERE ar.RequestID = ?""", (rid,))
    record_property("actual", f"request {row['RequestStatus']}, car still in branch {row['BranchID']}")
    assert row["RequestStatus"] == "Rejected" and row["BranchID"] == 1


def test_approval_unauthorized(record_property, users):
    vid, bid = booked_car(users)
    rid = aps.submit_request(users["sales"], "Discount", booking_id=bid, amount=90_000, reason="pytest")
    with pytest.raises(PermissionError) as e1:
        aps.decide(users["sales"], rid, "Approved", "")
    with pytest.raises(DatabaseError) as e2:
        aps.decide(users["finance"], rid, "Approved", "")
    with pytest.raises(PermissionError) as e3:
        aps.submit_request(users["workshop"], "Refund", booking_id=bid, amount=10)
    status = fetch_value(users["admin"], "SELECT RequestStatus FROM Approval_Requests WHERE RequestID = ?", (rid,))
    record_property("actual", f"sales decides -> {e1.value} | finance approves a discount -> {e2.value} | "
                              f"workshop submits refund -> {e3.value} | request still {status}")
    assert status == "Pending"


# Spare parts
def test_parts_issue(record_property, users):
    admin, shop = users["admin"], users["workshop"]
    job = ws.create_job(shop, make_customer(admin), None, "LEA-1234", "pytest brake job", "Urgent", None, 1)
    stock = fetch_one(admin, "SELECT TOP 1 StockID, Quantity FROM Part_Stock WHERE BranchID = 1 AND Quantity >= 2 ORDER BY StockID")
    ws.issue_parts(shop, job, int(stock["StockID"]), 2)
    after = fetch_value(admin, "SELECT Quantity FROM Part_Stock WHERE StockID = ?", (int(stock["StockID"]),))
    status = fetch_value(admin, "SELECT JobStatus FROM Service_Jobs WHERE ServiceJobID = ?", (job,))
    record_property("actual", f"stock {stock['Quantity']} -> {after}; job {job} {status}")
    assert after == stock["Quantity"] - 2 and status == "In Progress"


def test_parts_negative_stock(record_property, users):
    admin, shop = users["admin"], users["workshop"]
    job = ws.create_job(shop, make_customer(admin), None, "LEA-9999", "pytest", "Normal", None, 1)
    stock = fetch_one(admin, "SELECT TOP 1 StockID, Quantity FROM Part_Stock WHERE BranchID = 1 ORDER BY StockID")
    with pytest.raises(DatabaseError) as err:
        ws.issue_parts(shop, job, int(stock["StockID"]), int(stock["Quantity"]) + 1)
    with pytest.raises(DatabaseError) as err2:
        inv.record_stock_movement(users["inventory"], int(stock["StockID"]), "Adjustment", int(stock["Quantity"]) + 1, "")
    after = fetch_value(admin, "SELECT Quantity FROM Part_Stock WHERE StockID = ?", (int(stock["StockID"]),))
    record_property("actual", f"issue -> {err.value} | adjustment -> {err2.value} | stock stays {after}")
    assert after == stock["Quantity"]


def test_parts_procurement(record_property, users):
    admin = users["admin"]
    stock = fetch_one(admin, "SELECT TOP 1 StockID, Quantity FROM Part_Stock WHERE BranchID = 1 ORDER BY StockID DESC")
    sid = int(stock["StockID"])
    open_req = fetch_value(admin, "SELECT COUNT(*) FROM Approval_Requests WHERE StockID = ? AND RequestStatus = 'Pending'", (sid,))
    if open_req:
        pytest.skip("a pending request for this stock row already exists")
    rid = aps.submit_request(users["inventory"], "Procurement", stock_id=sid, quantity=20, reason="pytest restock")
    before = fetch_value(admin, "SELECT Quantity FROM Part_Stock WHERE StockID = ?", (sid,))
    aps.decide(users["finance"], rid, "Approved", "buy")
    after = fetch_value(admin, "SELECT Quantity FROM Part_Stock WHERE StockID = ?", (sid,))
    exp = fetch_value(admin, "SELECT COUNT(*) FROM Expenses WHERE Description = ?", (f"Approved procurement request #{rid}",))
    record_property("actual", f"stock {before} -> {after} after Finance approval; expense rows {exp}")
    assert after == before + 20 and exp == 1


# Transactions
def test_tx_success(record_property, users):
    vid = make_car(users["admin"])
    iid = make_inquiry(users["sales"])
    bid = bs.create_booking(users["sales"], iid, vid, 10_000, 750_000, "Cash")
    row = fetch_one(users["admin"], """SELECT (SELECT COUNT(*) FROM Payments WHERE BookingID = ?) AS Payments,
                                              (SELECT COUNT(*) FROM Invoices inv JOIN Payments p ON p.PaymentID = inv.PaymentID WHERE p.BookingID = ?) AS Invoices""", (bid, bid))
    record_property("actual", f"booking {bid}, payments {row['Payments']}, invoices {row['Invoices']}, car {vehicle_status(users['admin'], vid)}")
    assert row["Payments"] == 1 and row["Invoices"] == 1


def test_tx_rollback_procedure(record_property, users):
    vid = make_car(users["admin"])
    iid = make_inquiry(users["sales"])
    with pytest.raises(DatabaseError) as err:
        bs.create_booking(users["sales"], iid, vid, 0, 750_000, "Cheque")   # method not allowed by CHECK
    count = fetch_value(users["admin"], "SELECT COUNT(*) FROM Bookings WHERE InquiryID = ?", (iid,))
    record_property("actual", f"{str(err.value)[:70]}... | bookings for inquiry {count}, car {vehicle_status(users['admin'], vid)}")
    assert count == 0 and vehicle_status(users["admin"], vid) == "Available"


def test_tx_rollback_python(record_property, users):
    name = "pytest.rb" + new_phone()[-5:]
    with pytest.raises(DatabaseError):
        us.create_user(users["admin"], "Rollback User", name, "Secret#123", f"{name}@t.pk", "", "Sales Consultant", 1,
                       specialization="Bikes")    # not allowed by CK_SalesConsultants_Specialization
    count = fetch_value(users["admin"], "SELECT COUNT(*) FROM Users WHERE Username = ?", (name,))
    record_property("actual", f"consultant insert failed, Users rows for {name}: {count} (user insert rolled back)")
    assert count == 0


# Concurrency
def test_concurrent_booking(record_property, users):
    vid = make_car(users["admin"])
    inquiries = [make_inquiry(users["sales"]), make_inquiry(users["sales"])]
    results = []
    barrier = threading.Barrier(2)

    def attempt(iid):
        barrier.wait()
        try:
            results.append(("ok", bs.create_booking(users["sales"], iid, vid, 0, 0, "Cash")))
        except DatabaseError as error:
            results.append(("failed", str(error)))

    threads = [threading.Thread(target=attempt, args=(i,)) for i in inquiries]
    [t.start() for t in threads]
    [t.join() for t in threads]
    record_property("actual", "; ".join(f"{a}: {b}" for a, b in results))
    assert sorted(r[0] for r in results) == ["failed", "ok"]


# RBAC (database level)
DB_DENIED = [
    ("Sales Consultant", "SELECT TOP 1 PurchaseCost FROM Vehicles"),
    ("Sales Consultant", "SELECT TOP 1 * FROM Vehicle_Profit_View"),
    ("Sales Consultant", "INSERT INTO Expenses (BranchID, Category, Amount) VALUES (1, 'Other', 1)"),
    ("Workshop Manager", "SELECT TOP 1 * FROM Finance_Summary_View"),
    ("Workshop Manager", "UPDATE Part_Stock SET Quantity = 999 WHERE StockID = 1"),
    ("Inventory Manager", "UPDATE Part_Stock SET Quantity = 999 WHERE StockID = 1"),
    ("Inventory Manager", "SELECT TOP 1 * FROM Payments"),
    ("Finance Officer", "UPDATE Vehicles SET SellingPrice = 1 WHERE VehicleID = 1"),
    ("Finance Officer", "DELETE FROM Payments WHERE PaymentID = 1"),
    ("Administrator", "DELETE FROM Audit_Logs WHERE AuditID = 1"),
    ("Login", "SELECT TOP 1 PasswordHash FROM Users"),
]


@pytest.mark.parametrize("role,sql", DB_DENIED)
def test_rbac_database_denied(record_property, role, sql):
    conn = get_connection(role)
    try:
        with pytest.raises(Exception) as err:
            conn.cursor().execute(sql)
    finally:
        conn.close()
    message = str(err.value)
    short = message.split("[SQL Server]")[-1].split(" (")[0] if "[SQL Server]" in message else message
    record_property("actual", short[:110])
    assert "denied" in message.lower() or "50009" in message or "audit" in message.lower()


APP_DENIED = [
    ("sales", lambda u, admin: inv.add_vehicle(u, 1, 1, new_vin(), "X", 2026, 0, 1, 2, "New", 0)),
    ("workshop", lambda u, admin: ps.add_expense(u, 1, "Other", 100, None, "")),
    ("inventory", lambda u, admin: bs.create_booking(u, 1, 1, 0, 0, "Cash")),
    ("finance", lambda u, admin: ws.issue_parts(u, 1, 1, 1)),
    ("sales", lambda u, admin: us.audit_logs(u)),
]


@pytest.mark.parametrize("who,action", APP_DENIED, ids=["sales-add-vehicle", "workshop-add-expense",
                                                      "inventory-create-booking", "finance-issue-parts", "sales-audit-logs"])
def test_rbac_application_denied(record_property, users, who, action):
    with pytest.raises(PermissionError) as err:
        action(users[who], users["admin"])
    record_property("actual", f"PermissionError: {err.value}")
