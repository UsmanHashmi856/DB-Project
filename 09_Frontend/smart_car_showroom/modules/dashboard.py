"""Role-specific dashboard with KPI cards and charts."""
from datetime import date

import streamlit as st

from modules.ui import bar, current_user, load, pie, pkr, show_table, pkr_short
from services import reporting_service as rs
from services.booking_service import list_bookings
from services.customer_service import list_inquiries
from services.database_service import fetch_df, fetch_one
from services.inventory_service import low_stock
from services.workshop_service import service_jobs, workshops

YEAR_START = date(date.today().year, 1, 1)


def dashboard_page():
    user = current_user()
    st.title("Dashboard")
    st.caption(f"{user['full_name']} · {user['role']} · {user['branch_name']}")
    {
        "Administrator": _admin,
        "Sales Consultant": _sales,
        "Inventory Manager": _inventory,
        "Finance Officer": _finance,
        "Workshop Manager": _workshop,
    }[user["role"]](user)


def _admin(user):
    row = load(fetch_one, user, """
        SELECT (SELECT COUNT(*) FROM Customers) AS Customers,
               (SELECT COUNT(*) FROM Inquiries WHERE InquiryStatus NOT IN ('Booked', 'Delivered', 'Lost')) AS OpenLeads,
               (SELECT COUNT(*) FROM Vehicles WHERE VehicleStatus = 'Available') AS Available,
               (SELECT COUNT(*) FROM Vehicles WHERE VehicleStatus = 'Reserved') AS Reserved,
               (SELECT ISNULL(SUM(Amount), 0) FROM Payments WHERE PaymentType <> 'Refund'
                AND YEAR(PaymentDate) = YEAR(GETDATE()) AND MONTH(PaymentDate) = MONTH(GETDATE())) AS IncomeThisMonth,
               (SELECT COUNT(*) FROM Approval_Requests WHERE RequestStatus = 'Pending') AS PendingApprovals""")
    if row is None or getattr(row, "empty", False):
        return
    c = st.columns(6)
    c[0].metric("Customers", int(row["Customers"]))
    c[1].metric("Open leads", int(row["OpenLeads"]))
    c[2].metric("Cars available", int(row["Available"]))
    c[3].metric("Cars reserved", int(row["Reserved"]))
    c[4].metric("Income this month", pkr_short(row["IncomeThisMonth"]))
    c[5].metric("Pending approvals", int(row["PendingApprovals"]))

    left, right = st.columns(2)
    with left:
        df = load(rs.sales_by_branch, user, YEAR_START, date.today())
        if not df.empty:
            bar(df, "BranchName", "SalesValue", "Sales value by branch (this year)")
    with right:
        df = load(rs.inquiry_status_distribution, user, YEAR_START, date.today())
        if not df.empty:
            pie(df, "InquiryStatus", "Inquiries", "Inquiry status (this year)")
    st.subheader("Branch inventory")
    show_table(load(rs.branch_inventory, user), money=["CarStockValue"])


def _sales(user):
    leads = load(list_inquiries, user)
    bookings = load(list_bookings, user)
    open_leads = leads[~leads["InquiryStatus"].isin(["Booked", "Delivered", "Lost"])] if not leads.empty else leads
    c = st.columns(4)
    c[0].metric("My open leads", len(open_leads))
    c[1].metric("Hot leads", int((open_leads["Priority"] == "Hot").sum()) if not open_leads.empty else 0)
    active = bookings[bookings["BookingStatus"] == "Confirmed"] if not bookings.empty else bookings
    c[2].metric("My active bookings", len(active))
    done = bookings[bookings["BookingStatus"] == "Completed"] if not bookings.empty else bookings
    c[3].metric("Cars delivered", len(done))

    left, right = st.columns(2)
    with left:
        if not leads.empty:
            counts = leads.groupby("InquiryStatus").size().reset_index(name="Leads")
            pie(counts, "InquiryStatus", "Leads", "My leads by status")
    with right:
        st.subheader("Leads to follow up")
        if not open_leads.empty:
            show_table(open_leads[["InquiryID", "CustomerName", "CustomerPhone", "InterestedModel", "Priority",
                                   "InquiryStatus", "DaysOpen"]].head(10))
        else:
            st.info("No open leads.")


def _inventory(user):
    inv = load(rs.branch_inventory, user)
    low = load(low_stock, user)
    if not inv.empty:
        c = st.columns(4)
        c[0].metric("Cars available", int(inv["AvailableCars"].sum()))
        c[1].metric("Cars reserved", int(inv["ReservedCars"].sum()))
        c[2].metric("Car stock value", pkr_short(inv["CarStockValue"].sum()))
        c[3].metric("Low-stock part rows", len(low))
        left, right = st.columns(2)
        with left:
            bar(inv, "BranchName", ["AvailableCars", "ReservedCars"], "Car stock by branch")
        with right:
            age = load(rs.stock_ageing, user)
            if not age.empty:
                bar(age, "AgeGroup", "Cars", "Available cars by days in stock")
    st.subheader("Stock alerts")
    show_table(load(rs.low_stock_parts, user))


def _finance(user):
    today = date.today()
    fin = load(rs.finance_summary, user, YEAR_START, today)
    pending = load(rs.pending_approvals, user)
    if not fin.empty:
        month = fin[(fin["YearNo"] == today.year) & (fin["MonthNo"] == today.month)]
        c = st.columns(4)
        c[0].metric("Income this month", pkr_short(month["Income"].sum()))
        c[1].metric("Expenses this month", pkr_short(month["Expenses"].sum()))
        c[2].metric("Income this year", pkr_short(fin["Income"].sum()))
        c[3].metric("Pending approvals", int(pending["Pending"].sum()) if not pending.empty else 0)
        monthly = fin.groupby("Month")[["Income", "Expenses", "Refunds"]].sum().reset_index()
        bar(monthly, "Month", ["Income", "Expenses", "Refunds"], "Income and expenses per month (this year)")
    st.subheader("Bookings with a balance to pay")
    bk = load(list_bookings, user, "Confirmed")
    if not bk.empty:
        show_table(bk[bk["Balance"] > 0][["BookingID", "CustomerName", "Car", "BranchName", "NetPrice", "Balance"]],
                   money=["NetPrice", "Balance"])


def _workshop(user):
    jobs = load(service_jobs, user)
    shops = load(workshops, user)
    open_jobs = jobs[~jobs["JobStatus"].isin(["Completed", "Cancelled"])] if not jobs.empty else jobs
    c = st.columns(4)
    c[0].metric("Open jobs", len(open_jobs))
    c[1].metric("Urgent open jobs", int((open_jobs["JobPriority"] == "Urgent").sum()) if not open_jobs.empty else 0)
    c[2].metric("Overdue jobs", int((open_jobs["IsOverdue"] == "Yes").sum()) if not open_jobs.empty else 0)
    c[3].metric("Free service bays", int(shops["FreeBays"].sum()) if not shops.empty else 0)
    left, right = st.columns(2)
    with left:
        if not jobs.empty:
            counts = jobs.groupby("JobStatus").size().reset_index(name="Jobs")
            bar(counts, "JobStatus", "Jobs", "Jobs by status")
    with right:
        st.subheader("Urgent repairs")
        urgent = open_jobs[open_jobs["JobPriority"] == "Urgent"] if not open_jobs.empty else open_jobs
        if urgent.empty:
            st.info("No urgent open jobs.")
        else:
            show_table(urgent[["ServiceJobID", "CustomerName", "Vehicle", "JobStatus", "DueDate", "IsOverdue"]])
