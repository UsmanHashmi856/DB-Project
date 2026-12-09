"""User and branch management (Administrator)."""
import streamlit as st

from modules.ui import current_user, load, run_action, show_flash, show_table
from services import user_service as us
from services.auth_service import ROLES


def users_page():
    user = current_user()
    st.title("Users and Branches")
    show_flash()
    users_tab, branches_tab = st.tabs(["Users", "Branches"])
    br = load(us.list_branches, user)
    branch_ids = br["BranchID"].astype(int).tolist()
    branch_name = lambda i: "Head office (no branch)" if i is None else br.loc[br.BranchID == i, "BranchName"].iloc[0]

    with users_tab:
        df = load(us.list_users, user)
        show_table(df.drop(columns=["BranchID"], errors="ignore"), height=320)
        new_tab, edit_tab, pass_tab = st.tabs(["Create user", "Role / branch / active", "Reset password"])
        with new_tab:
            with st.form("new_user", clear_on_submit=True):
                c1, c2, c3 = st.columns(3)
                name = c1.text_input("Full name")
                username = c2.text_input("Username")
                password = c3.text_input("Password (min 8 characters)", type="password")
                email = c1.text_input("Email")
                phone = c2.text_input("Phone")
                role = c3.selectbox("Role", ROLES)
                branch = c1.selectbox("Branch", [None] + branch_ids, format_func=branch_name)
                spec = c2.selectbox("Specialization (consultants)", us.SPECIALIZATIONS)
                limit = c3.number_input("Discount limit (consultants)", 0.0, value=50000.0, step=5000.0)
                if st.form_submit_button("Create user", type="primary"):
                    run_action(us.create_user, lambda u: f"User created with ID {u}. The password is stored as a bcrypt hash.",
                               user, name, username, password, email, phone, role, branch, spec, limit)
        with edit_tab:
            if not df.empty:
                with st.form("edit_user"):
                    uid = st.selectbox("User", df["UserID"].astype(int).tolist(),
                                       format_func=lambda i: "{} ({})".format(*df.loc[df.UserID == i, ["FullName", "RoleName"]].iloc[0]))
                    row = df[df.UserID == uid].iloc[0]
                    c1, c2, c3 = st.columns(3)
                    role = c1.selectbox("Role", ROLES, ROLES.index(row["RoleName"]))
                    current_branch = None if row["BranchID"] is None or row["BranchID"] != row["BranchID"] else int(row["BranchID"])
                    options = [None] + branch_ids
                    branch = c2.selectbox("Branch", options, options.index(current_branch), format_func=branch_name)
                    active = c3.checkbox("Active", bool(row["IsActive"]))
                    st.caption("Pick the user, then change the values. A deactivated user cannot log in.")
                    if st.form_submit_button("Save", type="primary"):
                        run_action(us.update_user, "User updated.", user, uid, role, branch, active)
        with pass_tab:
            if not df.empty:
                with st.form("reset_pw", clear_on_submit=True):
                    uid = st.selectbox("User", df["UserID"].astype(int).tolist(), key="pw_user",
                                       format_func=lambda i: df.loc[df.UserID == i, "Username"].iloc[0])
                    pw = st.text_input("New password", type="password")
                    if st.form_submit_button("Reset password"):
                        run_action(us.reset_password, "Password changed.", user, uid, pw)

    with branches_tab:
        show_table(br, money=["MonthlyBudget"])
        c1, c2 = st.columns(2)
        with c1.form("new_branch", clear_on_submit=True):
            st.markdown("**Add branch**")
            name = st.text_input("Branch name")
            city = st.text_input("City")
            address = st.text_input("Address")
            phone = st.text_input("Phone")
            budget = st.number_input("Monthly budget (PKR)", 0.0, step=100000.0)
            if st.form_submit_button("Add branch", type="primary"):
                run_action(us.add_branch, "Branch added.", user, name, city, address, phone, budget)
        if not br.empty:
            with c2.form("edit_branch"):
                st.markdown("**Edit branch**")
                bid = st.selectbox("Branch", branch_ids, format_func=branch_name)
                row = br[br.BranchID == bid].iloc[0]
                phone = st.text_input("Phone", row["Phone"] or "")
                budget = st.number_input("Monthly budget (PKR)", 0.0, value=float(row["MonthlyBudget"]), step=100000.0)
                active = st.checkbox("Active", bool(row["IsActive"]))
                if st.form_submit_button("Save branch"):
                    run_action(us.update_branch, "Branch updated.", user, bid, phone, budget, active)
