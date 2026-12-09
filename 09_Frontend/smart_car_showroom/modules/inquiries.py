"""Inquiry management: register, update status, activities, consultant assignment, test drives."""
from datetime import date, datetime, time, timedelta

import streamlit as st

from modules.ui import current_user, load, run_action, show_flash, show_table
from services import customer_service as cs
from services.booking_service import available_vehicles
from services.database_service import fetch_df
from services.inventory_service import branches, car_models

SALES = "Sales Consultant"


def inquiries_page():
    user = current_user()
    st.title("My Inquiries" if user["role"] == SALES else "Inquiries")
    show_flash()

    c1, c2 = st.columns(2)
    status = c1.selectbox("Status", ["All"] + cs.INQUIRY_STATUSES, key="inq_status")
    branch_id = None
    if user["role"] != SALES:
        br = load(branches, user)
        choice = c2.selectbox("Branch", ["All"] + br["BranchName"].tolist(), key="inq_branch")
        if choice != "All":
            branch_id = int(br.loc[br.BranchName == choice, "BranchID"].iloc[0])
    df = load(cs.list_inquiries, user, None if status == "All" else status, branch_id)
    show_table(df, height=330)

    tabs = st.tabs(["Register inquiry", "Update status / activity", "Test drives"]
                   + ([] if user["role"] == SALES else ["Assign consultant"]))
    with tabs[0]:
        _register(user)
    with tabs[1]:
        _update(user, df)
    with tabs[2]:
        _test_drives(user, df)
    if user["role"] != SALES:
        with tabs[3]:
            _assign(user, df)


def _register(user):
    customers = load(fetch_df, user, "SELECT CustomerID, FullName, Phone FROM Customers ORDER BY FullName")
    models = load(car_models, user)
    br = load(branches, user)
    if customers.empty:
        st.info("Add the customer first on the Customers page.")
        return
    with st.form("new_inquiry", clear_on_submit=True):
        c1, c2 = st.columns(2)
        cid = c1.selectbox("Customer", customers["CustomerID"].tolist(),
                           format_func=lambda i: "{} ({})".format(*customers.loc[customers.CustomerID == i, ["FullName", "Phone"]].iloc[0]))
        model_id = c2.selectbox("Car model", [None] + models["CarModelID"].tolist(),
                                format_func=lambda i: "Not decided yet" if i is None else models.loc[models.CarModelID == i, "ModelLabel"].iloc[0])
        if user["role"] == SALES:
            branch_id = user["branch_id"]
            c1.text_input("Preferred branch", user["branch_name"], disabled=True)
        else:
            branch_id = c1.selectbox("Preferred branch", br["BranchID"].tolist(),
                                     format_func=lambda i: br.loc[br.BranchID == i, "BranchName"].iloc[0])
        inquiry_type = c2.selectbox("Inquiry type", cs.INQUIRY_TYPES)
        source = c1.selectbox("Source", cs.INQUIRY_SOURCES, index=3)
        priority = c2.selectbox("Priority", cs.PRIORITIES, index=1)
        notes = st.text_area("Notes", max_chars=300)
        if st.form_submit_button("Register inquiry", type="primary"):
            run_action(cs.register_inquiry, lambda i: f"Inquiry {i} registered.",
                       user, cid, branch_id, model_id, inquiry_type, source, priority, notes)
    if user["role"] == SALES:
        st.caption("A new inquiry is assigned to you automatically.")


def _pick_inquiry(df, key, open_only=True):
    if df.empty:
        st.info("No inquiries in the list above.")
        return None
    rows = df[~df["InquiryStatus"].isin(["Booked", "Delivered", "Lost"])] if open_only else df
    if rows.empty:
        st.info("No open inquiries in the list above.")
        return None
    return st.selectbox("Inquiry", rows["InquiryID"].astype(int).tolist(), key=key,
                        format_func=lambda i: "#{} {} - {} ({})".format(
                            i, *rows.loc[rows.InquiryID == i, ["CustomerName", "InterestedModel", "InquiryStatus"]].iloc[0].fillna("-")))


def _update(user, df):
    inquiry_id = _pick_inquiry(df, "upd_inquiry")
    if inquiry_id is None:
        return
    left, right = st.columns(2)
    with left:
        with st.form("status_form"):
            new_status = st.selectbox("New status", ["Contacted", "Test Drive", "Negotiation", "Lost"])
            notes = st.text_input("Note")
            if st.form_submit_button("Update status", type="primary"):
                run_action(cs.update_inquiry_status, "Inquiry status updated.", user, inquiry_id, new_status, notes)
        st.caption("Booked and Delivered are set automatically by the booking and delivery.")
    with right:
        with st.form("activity_form"):
            act = st.selectbox("Activity", cs.ACTIVITY_TYPES)
            notes = st.text_input("Activity notes")
            if st.form_submit_button("Log activity"):
                run_action(cs.add_activity, "Activity saved.", user, inquiry_id, act, notes)
    st.markdown("**Activity history**")
    show_table(load(cs.inquiry_activities, user, inquiry_id))


def _test_drives(user, df):
    show_table(load(cs.list_test_drives, user), height=220)
    inquiry_id = _pick_inquiry(df, "td_inquiry")
    if inquiry_id is not None:
        branch_id = user["branch_id"] if user["role"] == SALES else None
        cars = load(available_vehicles, user, branch_id)
        with st.form("td_form"):
            c1, c2, c3 = st.columns(3)
            vehicle_id = c1.selectbox("Car", cars["VehicleID"].tolist(),
                                      format_func=lambda i: "{} {} {} - {}".format(
                                          *cars.loc[cars.VehicleID == i, ["Make", "ModelName", "Colour", "BranchName"]].iloc[0]))
            day = c2.date_input("Date", date.today() + timedelta(days=1))
            at = c3.time_input("Time", time(11, 0))
            if st.form_submit_button("Schedule test drive", type="primary"):
                if vehicle_id is None:
                    st.error("No available car to choose.")
                else:
                    run_action(cs.schedule_test_drive, "Test drive scheduled.", user, inquiry_id, vehicle_id,
                               datetime.combine(day, at))
    drives = load(cs.list_test_drives, user)
    open_drives = drives[drives["TestDriveStatus"] == "Scheduled"] if not drives.empty else drives
    if not open_drives.empty:
        with st.form("td_result"):
            st.markdown("**Record test drive result**")
            c1, c2 = st.columns(2)
            td = c1.selectbox("Test drive", open_drives["TestDriveID"].tolist(),
                              format_func=lambda i: "#{} {} - {}".format(
                                  i, *open_drives.loc[open_drives.TestDriveID == i, ["CustomerName", "Car"]].iloc[0]))
            result = c2.selectbox("Result", ["Completed", "Cancelled"])
            feedback = st.text_input("Customer feedback")
            if st.form_submit_button("Save result"):
                run_action(cs.update_test_drive, "Test drive updated.", user, td, result, feedback)


def _assign(user, df):
    inquiry_id = _pick_inquiry(df, "as_inquiry")
    if inquiry_id is None:
        return
    branch_id = int(load(fetch_df, user, "SELECT BranchID FROM Inquiries WHERE InquiryID = ?", (inquiry_id,)).iloc[0, 0])
    cons = load(fetch_df, user, """
        SELECT sc.ConsultantID, u.FullName, sc.ConsultantStatus,
               (SELECT COUNT(*) FROM Inquiries i WHERE i.ConsultantID = sc.ConsultantID
                AND i.InquiryStatus NOT IN ('Booked', 'Delivered', 'Lost')) AS ActiveLeads
        FROM Sales_Consultants sc JOIN Users u ON u.UserID = sc.UserID
        WHERE u.BranchID = ? AND u.IsActive = 1 ORDER BY ActiveLeads""", (branch_id,))
    show_table(cons)
    with st.form("assign_form"):
        choice = st.selectbox("Consultant", [None] + cons["ConsultantID"].astype(int).tolist(),
                              format_func=lambda i: "Automatic (least busy available consultant)" if i is None
                              else cons.loc[cons.ConsultantID == i, "FullName"].iloc[0])
        if st.form_submit_button("Assign", type="primary"):
            run_action(cs.assign_consultant, lambda c: f"Inquiry {inquiry_id} assigned to consultant {c}.",
                       user, inquiry_id, choice)
