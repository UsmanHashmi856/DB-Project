"""Workshop management: workshops (capacity) and service jobs."""
from datetime import date, timedelta

import streamlit as st

from modules.ui import bar, current_user, load, run_action, show_flash, show_table
from services import workshop_service as ws
from services.database_service import fetch_df
from services.inventory_service import branches


def workshops_page():
    user = current_user()
    st.title("Workshops")
    show_flash()
    df = load(ws.workshops, user)
    show_table(df)
    if not df.empty:
        bar(df, "WorkshopName", ["ActiveJobs", "FreeBays"], "Service bay usage")
    if user["role"] != "Administrator":
        return
    reg_tab, edit_tab = st.tabs(["Register workshop", "Edit workshop"])
    with reg_tab:
        br = load(branches, user)
        with st.form("reg_workshop", clear_on_submit=True):
            c1, c2 = st.columns(2)
            branch_id = c1.selectbox("Branch", br["BranchID"].tolist(), format_func=lambda i: br.loc[br.BranchID == i, "BranchName"].iloc[0])
            name = c2.text_input("Workshop name")
            bays = c1.number_input("Service bay capacity", 1, 100, 4)
            phone = c2.text_input("Phone")
            if st.form_submit_button("Register", type="primary"):
                run_action(ws.register_workshop, "Workshop registered.", user, branch_id, name, bays, phone)
    with edit_tab:
        if not df.empty:
            with st.form("edit_workshop"):
                wid = st.selectbox("Workshop", df["WorkshopID"].astype(int).tolist(),
                                   format_func=lambda i: df.loc[df.WorkshopID == i, "WorkshopName"].iloc[0])
                row = df[df.WorkshopID == wid].iloc[0]
                bays = st.number_input("Service bay capacity", 1, 100, int(row["BayCapacity"]))
                active = st.checkbox("Active", bool(row["IsActive"]))
                if st.form_submit_button("Save"):
                    run_action(ws.update_workshop, "Workshop updated.", user, wid, bays, active)


def service_jobs_page():
    user = current_user()
    st.title("Service Jobs")
    show_flash()
    c1, c2 = st.columns(2)
    status = c1.selectbox("Status", [None] + ws.JOB_STATUSES, format_func=lambda x: "All" if x is None else x)
    priority = c2.selectbox("Priority", [None] + ws.PRIORITIES, format_func=lambda x: "All" if x is None else x)
    jobs = load(ws.service_jobs, user, status, priority)
    show_table(jobs.drop(columns=["WorkshopID"], errors="ignore"), money=["PartsCost", "ServiceCharge"], height=320)
    all_jobs = load(ws.service_jobs, user)
    open_jobs = all_jobs[~all_jobs["JobStatus"].isin(["Completed", "Cancelled"])] if not all_jobs.empty else all_jobs
    shops = load(ws.workshops, user)

    new_tab, assign_tab, parts_tab, done_tab = st.tabs(["New job", "Assign to workshop", "Issue parts", "Complete / cancel"])
    with new_tab:
        customers = load(fetch_df, user, "SELECT CustomerID, FullName, Phone FROM Customers ORDER BY FullName")
        cars = load(ws.sold_cars, user)
        with st.form("new_job", clear_on_submit=True):
            c1, c2 = st.columns(2)
            cid = c1.selectbox("Customer", customers["CustomerID"].tolist(),
                               format_func=lambda i: "{} ({})".format(*customers.loc[customers.CustomerID == i, ["FullName", "Phone"]].iloc[0]))
            vid = c2.selectbox("Car bought from us", [None] + cars["VehicleID"].tolist(),
                               format_func=lambda i: "Other car (type reg. no.)" if i is None else cars.loc[cars.VehicleID == i, "Label"].iloc[0])
            reg = c1.text_input("Registration no. (for other cars)")
            priority = c2.selectbox("Priority", ws.PRIORITIES)
            due = c1.date_input("Due date", date.today() + timedelta(days=3))
            wid = c2.selectbox("Workshop", [None] + shops["WorkshopID"].tolist(),
                               format_func=lambda i: "Assign later" if i is None else shops.loc[shops.WorkshopID == i, "WorkshopName"].iloc[0])
            desc = st.text_area("Job description", max_chars=300)
            if st.form_submit_button("Create job", type="primary"):
                run_action(ws.create_job, lambda j: f"Service job {j} created.", user, cid, vid, reg, desc, priority, due, wid)
    with assign_tab:
        pending = open_jobs[open_jobs["JobStatus"] == "Pending"] if not open_jobs.empty else open_jobs
        if pending.empty or shops.empty:
            st.info("No pending job.")
        else:
            with st.form("assign_job"):
                jid = st.selectbox("Pending job", pending["ServiceJobID"].astype(int).tolist(),
                                   format_func=lambda i: "#{} {} - {}".format(i, *pending.loc[pending.ServiceJobID == i, ["CustomerName", "JobDescription"]].iloc[0]))
                wid = st.selectbox("Workshop", shops["WorkshopID"].tolist(),
                                   format_func=lambda i: "{} ({} free bays)".format(*shops.loc[shops.WorkshopID == i, ["WorkshopName", "FreeBays"]].iloc[0]))
                if st.form_submit_button("Assign", type="primary"):
                    run_action(ws.assign_job, f"Job {jid} assigned.", user, jid, wid)
    working = open_jobs[open_jobs["JobStatus"].isin(["Assigned", "In Progress"])] if not open_jobs.empty else open_jobs
    with parts_tab:
        if working.empty:
            st.info("No assigned or in-progress job.")
        else:
            stock = load(ws.branch_stock, user)
            with st.form("issue_parts"):
                c1, c2, c3 = st.columns([2, 2, 1])
                jid = c1.selectbox("Job", working["ServiceJobID"].astype(int).tolist(),
                                   format_func=lambda i: "#{} {} ({})".format(i, *working.loc[working.ServiceJobID == i, ["CustomerName", "WorkshopName"]].iloc[0]))
                sid = c2.selectbox("Part", stock["StockID"].astype(int).tolist(),
                                   format_func=lambda i: "{} - qty {} (branch {})".format(*stock.loc[stock.StockID == i, ["Part", "Quantity", "BranchID"]].iloc[0]))
                qty = c3.number_input("Quantity", 1, 1000, 1)
                if st.form_submit_button("Issue parts", type="primary"):
                    run_action(ws.issue_parts, "Parts issued. Stock reduced by the database trigger.", user, jid, sid, qty)
    with done_tab:
        if open_jobs.empty:
            st.info("No open job.")
        else:
            jid = st.selectbox("Open job", open_jobs["ServiceJobID"].astype(int).tolist(), key="done_job",
                               format_func=lambda i: "#{} {} - {} ({})".format(i, *open_jobs.loc[open_jobs.ServiceJobID == i, ["CustomerName", "JobDescription", "JobStatus"]].iloc[0]))
            st.markdown("**Parts used**")
            show_table(load(ws.job_parts, user, jid), money=["UnitPrice", "Cost"])
            c1, c2 = st.columns(2)
            with c1.form("complete_job"):
                charge = st.number_input("Service charge (PKR)", 0.0, step=500.0)
                if st.form_submit_button("Complete job", type="primary"):
                    run_action(ws.complete_job, f"Job {jid} completed.", user, jid, charge)
            with c2.form("cancel_job"):
                st.write("Cancel this job (no charge).")
                if st.form_submit_button("Cancel job"):
                    run_action(ws.cancel_job, f"Job {jid} cancelled.", user, jid)
