"""Smart Car Showroom Management System - Streamlit entry point.

Run with:  streamlit run app.py
"""
import streamlit as st

from modules.approvals import approvals_page
from modules.audit import audit_page
from modules.authentication import guard, login_page, logout
from modules.bookings import bookings_page
from modules.consultants import consultants_page
from modules.customers import customers_page
from modules.dashboard import dashboard_page
from modules.finance import expenses_page, invoices_page, payments_page
from modules.inquiries import inquiries_page
from modules.inventory import inventory_page
from modules.reports import reports_page
from modules.users import users_page
from modules.vehicles import vehicles_page
from modules.workshop import service_jobs_page, workshops_page

st.set_page_config(page_title="Smart Car Showroom", page_icon="🚗", layout="wide")

# (function, title, url, icon, roles that may open it)
ADMIN, SALES, WORKSHOP, INVENTORY, FINANCE = (
    "Administrator", "Sales Consultant", "Workshop Manager", "Inventory Manager", "Finance Officer")
ALL = (ADMIN, SALES, WORKSHOP, INVENTORY, FINANCE)

PAGES = [
    ("Overview", dashboard_page, "Dashboard", "dashboard", ":material/dashboard:", ALL),
    ("Sales", customers_page, "Customers", "customers", ":material/group:", (ADMIN, SALES, WORKSHOP)),
    ("Sales", inquiries_page, "Inquiries", "inquiries", ":material/contact_phone:", (ADMIN, SALES)),
    ("Sales", consultants_page, "Sales Consultants", "consultants", ":material/badge:", (ADMIN,)),
    ("Sales", vehicles_page, "Vehicles", "vehicles", ":material/directions_car:", (ADMIN, SALES, INVENTORY)),
    ("Sales", bookings_page, "Bookings", "bookings", ":material/event_available:", (ADMIN, SALES, FINANCE)),
    ("Finance", payments_page, "Payments", "payments", ":material/payments:", (ADMIN, FINANCE)),
    ("Finance", invoices_page, "Invoices", "invoices", ":material/receipt_long:", (ADMIN, FINANCE)),
    ("Finance", expenses_page, "Expenses", "expenses", ":material/account_balance_wallet:", (ADMIN, FINANCE)),
    ("Operations", inventory_page, "Parts Inventory", "inventory", ":material/inventory_2:", (ADMIN, INVENTORY)),
    ("Operations", workshops_page, "Workshops", "workshops", ":material/garage:", (ADMIN, WORKSHOP)),
    ("Operations", service_jobs_page, "Service Jobs", "service-jobs", ":material/build:", (ADMIN, WORKSHOP)),
    ("Operations", approvals_page, "Approvals", "approvals", ":material/rule:", ALL),
    ("Admin", users_page, "Users", "users", ":material/manage_accounts:", (ADMIN,)),
    ("Admin", reports_page, "Reports", "reports", ":material/bar_chart:", (ADMIN, INVENTORY, FINANCE)),
    ("Admin", audit_page, "Audit Logs", "audit-logs", ":material/history:", (ADMIN,)),
]


def main():
    user = st.session_state.get("user")
    if user is None:
        st.navigation([st.Page(login_page, title="Login", icon=":material/login:")], position="hidden").run()
        return

    sections = {}
    for section, func, title, url, icon, roles in PAGES:
        if user["role"] in roles:
            sections.setdefault(section, []).append(
                st.Page(guard(func, roles), title=title, url_path=url, icon=icon, default=(url == "dashboard")))

    with st.sidebar:
        st.markdown(f"### 🚗 Smart Car Showroom")
        st.markdown(f"**{user['full_name']}**  \n{user['role']}  \n{user['branch_name']}")
        if st.button("Log out", icon=":material/logout:", width="stretch"):
            logout()

    st.navigation(sections, expanded=True).run()


main()
