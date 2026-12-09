"""Customer management: add, edit, view and search."""
import streamlit as st

from modules.ui import current_user, load, run_action, show_flash, show_table
from services import customer_service as cs
from services.auth_service import has_role


def customers_page():
    user = current_user()
    st.title("Customers")
    show_flash()
    can_edit = has_role(user, "Administrator", "Sales Consultant")

    text = st.text_input("Search by name, phone or CNIC", key="cust_search")
    df = load(cs.search_customers, user, text)
    show_table(df, height=320)
    if not can_edit:
        return

    add_tab, edit_tab = st.tabs(["Add customer", "Edit customer"])
    with add_tab:
        with st.form("add_customer", clear_on_submit=True):
            c1, c2 = st.columns(2)
            name = c1.text_input("Full name *")
            cnic = c2.text_input("CNIC * (12345-1234567-1)")
            phone = c1.text_input("Phone *")
            email = c2.text_input("Email")
            city = c1.text_input("City")
            address = c2.text_input("Address")
            if st.form_submit_button("Add customer", type="primary"):
                run_action(cs.add_customer, lambda cid: f"Customer added with ID {cid}.",
                           user, name, cnic, phone, email, address, city)
    with edit_tab:
        if df.empty:
            st.info("Search for a customer first.")
            return
        ids = df["CustomerID"].astype(int).tolist()
        cid = st.selectbox("Customer", ids, format_func=lambda i: f"{i} - {df.loc[df.CustomerID == i, 'FullName'].iloc[0]}")
        row = df[df["CustomerID"] == cid].iloc[0]
        with st.form("edit_customer"):
            c1, c2 = st.columns(2)
            name = c1.text_input("Full name", row["FullName"])
            phone = c2.text_input("Phone", row["Phone"])
            email = c1.text_input("Email", row["Email"] or "")
            city = c2.text_input("City", row["City"] or "")
            address = st.text_input("Address", row["Address"] or "")
            st.caption(f"CNIC {row['CNIC']} cannot be changed.")
            if st.form_submit_button("Save changes", type="primary"):
                run_action(cs.update_customer, "Customer updated.", user, cid, name, phone, email, address, city)
