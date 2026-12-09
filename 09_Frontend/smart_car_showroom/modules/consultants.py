"""Sales consultant management (Administrator)."""
import streamlit as st

from modules.ui import bar, current_user, load, run_action, show_flash, show_table
from services import user_service as us


def consultants_page():
    user = current_user()
    st.title("Sales Consultants")
    show_flash()
    df = load(us.consultants, user)
    show_table(df, money=["DiscountLimit"])
    if df.empty:
        return
    bar(df, "FullName", ["ActiveLeads", "Bookings"], "Active leads and bookings per consultant")

    cid = st.selectbox("Consultant", df["ConsultantID"].astype(int).tolist(),
                       format_func=lambda i: df.loc[df.ConsultantID == i, "FullName"].iloc[0])
    row = df[df["ConsultantID"] == cid].iloc[0]
    left, right = st.columns([1, 2])
    with left:
        with st.form("consultant_form"):
            spec = st.selectbox("Specialization", us.SPECIALIZATIONS, us.SPECIALIZATIONS.index(row["Specialization"]))
            limit = st.number_input("Discount limit (PKR)", min_value=0.0, value=float(row["DiscountLimit"]), step=5000.0)
            st.caption(f"Status: {row['ConsultantStatus']} (updated automatically from the active leads)")
            if st.form_submit_button("Save profile", type="primary"):
                run_action(us.update_consultant, "Consultant profile saved.", user, cid, spec, limit)
    with right:
        st.markdown("**Activity history**")
        show_table(load(us.consultant_activities, user, cid), height=300)
