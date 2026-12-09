"""Audit log viewer (Administrator, read only). Rows are written only by the triggers."""
import streamlit as st

from modules.ui import current_user, date_range, load, show_table
from services.user_service import audit_logs

TABLES = ["Bookings", "Payments", "Vehicles", "Approval_Requests"]


def audit_page():
    user = current_user()
    st.title("Audit Logs")
    st.caption("Written by the database triggers. Nobody can change or delete these rows (trigger + DENY).")
    start, end = date_range("audit", days=90)
    c1, c2 = st.columns(2)
    table = c1.selectbox("Table", [None] + TABLES, format_func=lambda x: "All" if x is None else x)
    action = c2.selectbox("Action", [None, "INSERT", "UPDATE"], format_func=lambda x: "All" if x is None else x)
    df = load(audit_logs, user, table, action, start, end)
    st.caption(f"{len(df)} records")
    show_table(df, height=500)
