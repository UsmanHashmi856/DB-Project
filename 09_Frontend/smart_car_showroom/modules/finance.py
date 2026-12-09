"""Financial management: payments, invoices and expenses."""
from datetime import date

import streamlit as st

from modules.ui import current_user, date_range, load, pkr, run_action, show_flash, show_table, pkr_short
from services import payment_service as ps
from services.booking_service import PAYMENT_METHODS, list_bookings
from services.inventory_service import branches


def payments_page():
    user = current_user()
    st.title("Payments")
    show_flash()
    record_tab, history_tab = st.tabs(["Record payment", "Payment history"])
    with record_tab:
        bookings = load(list_bookings, user, "Confirmed")
        due = bookings[bookings["Balance"] > 0] if not bookings.empty else bookings
        if due.empty:
            st.info("No confirmed booking has a balance to pay.")
        else:
            bid = st.selectbox("Booking", due["BookingID"].astype(int).tolist(),
                               format_func=lambda i: "#{} {} - {} (balance {})".format(
                                   i, *due.loc[due.BookingID == i, ["CustomerName", "Car"]].iloc[0],
                                   pkr(due.loc[due.BookingID == i, "Balance"].iloc[0])))
            balance = float(due.loc[due.BookingID == bid, "Balance"].iloc[0])
            with st.form("payment_form"):
                c1, c2, c3 = st.columns(3)
                amount = c1.number_input("Amount (PKR)", 0.0, value=balance, step=50000.0)
                ptype = c2.selectbox("Payment type", ps.PAYMENT_TYPES, index=1)
                method = c3.selectbox("Method", PAYMENT_METHODS)
                bank = c1.text_input("Bank name (for bank payments)")
                ref = c2.text_input("Reference / cheque no.")
                st.caption("This records a payment received at the showroom. No real bank gateway is used.")
                if st.form_submit_button("Record payment", type="primary"):
                    run_action(ps.record_payment, lambda inv: f"Payment recorded. Invoice {inv} created.",
                               user, bid, amount, ptype, method, bank, ref)
    with history_tab:
        start, end = date_range("pay")
        ptype = st.selectbox("Type", [None] + ps.PAYMENT_TYPES + ["Refund"], format_func=lambda x: "All" if x is None else x)
        df = load(ps.list_payments, user, start, end, ptype)
        if not df.empty:
            c = st.columns(3)
            c[0].metric("Payments", len(df))
            c[1].metric("Received", pkr_short(df.loc[df.PaymentType != "Refund", "Amount"].sum()))
            c[2].metric("Refunded", pkr_short(df.loc[df.PaymentType == "Refund", "Amount"].sum()))
        show_table(df, money=["Amount"])


def invoices_page():
    user = current_user()
    st.title("Invoices")
    text = st.text_input("Search invoice number or customer")
    df = load(ps.list_invoices, user, text)
    show_table(df, money=["Amount"], height=300)
    if df.empty:
        return
    inv_id = st.selectbox("Open invoice", df["InvoiceID"].astype(int).tolist(),
                          format_func=lambda i: df.loc[df.InvoiceID == i, "InvoiceNumber"].iloc[0])
    row = load(ps.invoice_details, user, inv_id)
    if row is None or getattr(row, "empty", False):
        return
    text = f"""SMART CAR SHOWROOM - {row['BranchName']}
INVOICE {row['InvoiceNumber']}          Date: {row['InvoiceDate']:%d %b %Y %H:%M}

Customer : {row['CustomerName']}   CNIC: {row['CNIC']}   Phone: {row['Phone']}
Address  : {row['Address'] or '-'}, {row['City'] or ''}

Vehicle  : {row['Car']}   Colour: {row['Colour']}
VIN      : {row['VIN']}   Booking #{row['BookingID']}

Sale price        {pkr(row['SalePrice'])}
Discount          {pkr(row['DiscountAmount'])}
This payment      {pkr(row['Amount'])}  ({row['PaymentType']}, {row['PaymentMethod']}{', ' + row['BankName'] if row['BankName'] else ''}{', ref ' + row['ReferenceNo'] if row['ReferenceNo'] else ''})
Balance remaining {pkr(row['Balance'])}
"""
    st.code(text, language=None)
    st.download_button("Download invoice (.txt)", text, file_name=f"{row['InvoiceNumber']}.txt")


def expenses_page():
    user = current_user()
    st.title("Expenses")
    show_flash()
    br = load(branches, user)
    start, end = date_range("exp")
    b = st.selectbox("Branch", [None] + br["BranchID"].tolist(),
                     format_func=lambda i: "All" if i is None else br.loc[br.BranchID == i, "BranchName"].iloc[0])
    df = load(ps.list_expenses, user, start, end, b)
    if not df.empty:
        st.metric("Total expenses", pkr_short(df["Amount"].sum()))
    show_table(df, money=["Amount"], height=300)
    with st.form("expense_form", clear_on_submit=True):
        st.markdown("**Add expense**")
        c1, c2, c3 = st.columns(3)
        branch_id = c1.selectbox("Branch", br["BranchID"].tolist(),
                                 format_func=lambda i: br.loc[br.BranchID == i, "BranchName"].iloc[0])
        category = c2.selectbox("Category", ps.EXPENSE_CATEGORIES)
        amount = c3.number_input("Amount (PKR)", 0.0, step=1000.0)
        day = c1.date_input("Date", date.today())
        desc = st.text_input("Description")
        if st.form_submit_button("Add expense", type="primary"):
            run_action(ps.add_expense, "Expense saved.", user, branch_id, category, amount, day, desc)
