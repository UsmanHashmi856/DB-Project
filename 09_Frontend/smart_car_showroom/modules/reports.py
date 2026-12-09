"""MIS reports and analytics. Each tab is shown only to the roles allowed to see it, and the
queries use views that those roles have SELECT permission on."""
from datetime import date

import streamlit as st

from modules.ui import bar, current_user, date_range, line, load, pie, pkr, show_table, pkr_short
from services import reporting_service as rs
from services.inventory_service import branches

ADMIN, FINANCE, INVENTORY = "Administrator", "Finance Officer", "Inventory Manager"
TABS = {
    "Sales": (ADMIN, FINANCE),
    "Leads and consultants": (ADMIN,),
    "Inventory": (ADMIN, INVENTORY),
    "Finance": (ADMIN, FINANCE),
    "Approvals and workshop": (ADMIN, FINANCE),
}


def reports_page():
    user = current_user()
    st.title("MIS Reports")
    allowed = [name for name, roles in TABS.items() if user["role"] in roles]
    if not allowed:
        st.error("Your role has no reports.")
        return

    with st.container(border=True):
        st.markdown("**Filters**")
        start, end = date_range("rep", days=365)
        br = load(branches, user)
        branch_id = st.selectbox("Branch", [None] + br["BranchID"].tolist(), key="rep_branch",
                                 format_func=lambda i: "All branches" if i is None else br.loc[br.BranchID == i, "BranchName"].iloc[0])

    shown = dict(zip(allowed, st.tabs(allowed)))
    if "Sales" in shown:
        with shown["Sales"]:
            _sales(user, start, end, branch_id)
    if "Leads and consultants" in shown:
        with shown["Leads and consultants"]:
            _leads(user, start, end, branch_id)
    if "Inventory" in shown:
        with shown["Inventory"]:
            _inventory(user)
    if "Finance" in shown:
        with shown["Finance"]:
            _finance(user, start, end, branch_id)
    if "Approvals and workshop" in shown:
        with shown["Approvals and workshop"]:
            _approvals(user, branch_id)


def _sales(user, start, end, branch_id):
    by_branch = load(rs.sales_by_branch, user, start, end, branch_id)
    if by_branch.empty:
        st.info("No sales in this period.")
        return
    c = st.columns(3)
    c[0].metric("Cars booked", int(by_branch["CarsBooked"].sum()))
    c[1].metric("Sales value", pkr_short(by_branch["SalesValue"].sum()))
    c[2].metric("Discount given", pkr_short(by_branch["TotalDiscount"].sum()))
    left, right = st.columns(2)
    with left:
        bar(by_branch, "BranchName", "SalesValue", "1. Sales by branch")
    with right:
        by_model = load(rs.sales_by_model, user, start, end, branch_id)
        bar(by_model.head(10), "CarsBooked", "CarModel", "2. Sales by model (top 10)", orientation="h")
    monthly = load(rs.monthly_sales, user, start, end, branch_id)
    line(monthly, "SalesMonth", "SalesValue", "3. Monthly sales value")

    st.markdown("**Drill-down: bookings of one branch**")
    pick = st.selectbox("Branch", by_branch["BranchName"].tolist(), key="drill_branch")
    show_table(load(rs.sales_details, user, start, end, pick), money=["SalePrice", "DiscountAmount", "NetPrice"])

    st.markdown("**10. Booking-to-delivery time**")
    show_table(load(rs.booking_to_delivery, user, start, end, branch_id))


def _leads(user, start, end, branch_id):
    left, right = st.columns(2)
    with left:
        dist = load(rs.inquiry_status_distribution, user, start, end, branch_id)
        if not dist.empty:
            pie(dist, "InquiryStatus", "Inquiries", "7. Inquiry status distribution")
    with right:
        resp = load(rs.lead_response_time, user, start, end, branch_id)
        if not resp.empty:
            bar(resp, "Consultant", "AvgHoursToFirstContact", "9. Lead response time (hours to first contact)")
    st.markdown("**8. Consultant performance**")
    perf = load(rs.consultant_performance, user, start, end, branch_id)
    show_table(perf)
    if not perf.empty:
        bar(perf, "Consultant", ["Leads", "Won", "Lost"], "Leads won and lost per consultant")


def _inventory(user):
    left, right = st.columns(2)
    with left:
        avail = load(rs.available_by_branch, user)
        if not avail.empty:
            bar(avail, "BranchName", "AvailableCars", "4. Available vehicles by branch")
    with right:
        age = load(rs.stock_ageing, user)
        if not age.empty:
            bar(age, "AgeGroup", "Cars", "6. Vehicle stock ageing")
    st.markdown("**Branch inventory summary**")
    show_table(load(rs.branch_inventory, user), money=["CarStockValue"])
    st.markdown("**5. Reserved vehicles**")
    show_table(load(rs.reserved_vehicles, user), money=["SellingPrice"])
    st.markdown("**16. Low-stock parts**")
    show_table(load(rs.low_stock_parts, user))


def _finance(user, start, end, branch_id):
    fin = load(rs.finance_summary, user, start, end, branch_id)
    if not fin.empty:
        c = st.columns(4)
        c[0].metric("11. Total payments", pkr_short(fin["Income"].sum()))
        c[1].metric("Refunds", pkr_short(fin["Refunds"].sum()))
        c[2].metric("12. Total expenses", pkr_short(fin["Expenses"].sum()))
        c[3].metric("Net cash flow", pkr_short(fin["NetCashFlow"].sum()))
        monthly = fin.groupby("Month")[["Income", "Expenses"]].sum().reset_index()
        bar(monthly, "Month", ["Income", "Expenses"], "13. Financial summary per month")
        st.markdown("**Per branch and month**")
        show_table(fin.drop(columns=["YearNo", "MonthNo"]), money=["Income", "Refunds", "Expenses", "NetCashFlow", "MonthlyBudget"])
    left, right = st.columns(2)
    with left:
        st.markdown("**Payments by type and method**")
        show_table(load(rs.payment_totals, user, start, end), money=["Total"])
    with right:
        exp = load(rs.expense_totals, user, start, end)
        if not exp.empty:
            pie(exp, "Category", "Total", "Expenses by category")
    st.markdown("**Profit by model (sold cars)**")
    show_table(load(rs.profit_by_model, user), money=["Revenue", "Margin"])


def _approvals(user, branch_id):
    st.markdown("**14. Pending approvals**")
    show_table(load(rs.pending_approvals, user))
    st.markdown("**Approval statistics**")
    show_table(load(rs.approval_statistics, user))
    if user["role"] == ADMIN:
        st.markdown("**15. Workshop job statistics**")
        stats = load(rs.workshop_statistics, user, branch_id)
        show_table(stats, money=["ServiceIncome", "PartsCost"])
        if not stats.empty:
            bar(stats, "Workshop", "Jobs", "Jobs per workshop by status", color="JobStatus")
