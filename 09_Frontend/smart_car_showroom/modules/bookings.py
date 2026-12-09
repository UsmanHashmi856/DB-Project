"""Booking management: create booking (sp_CreateBooking), booking history, delivery."""
import streamlit as st

from modules.ui import current_user, load, pkr, run_action, show_flash, show_table, pkr_short
from services import booking_service as bs


def bookings_page():
    user = current_user()
    st.title("Bookings")
    show_flash()
    status = st.selectbox("Status", [None, "Confirmed", "Completed", "Cancelled"],
                          format_func=lambda s: "All" if s is None else s)
    df = load(bs.list_bookings, user, status)
    show_table(df.drop(columns=["InquiryID", "ConsultantID", "BranchID"], errors="ignore"),
               money=["SalePrice", "DiscountAmount", "NetPrice", "Balance"], height=330)

    tabs = []
    if user["role"] in ("Administrator", "Sales Consultant"):
        tabs.append("Create booking")
    tabs.append("Booking details")
    if user["role"] in ("Administrator", "Finance Officer"):
        tabs.append("Deliver vehicle")
    shown = dict(zip(tabs, st.tabs(tabs)))

    if "Create booking" in shown:
        with shown["Create booking"]:
            _create(user)
    with shown["Booking details"]:
        if not df.empty:
            bid = st.selectbox("Booking", df["BookingID"].astype(int).tolist(),
                               format_func=lambda i: "#{} {} - {}".format(i, *df.loc[df.BookingID == i, ["CustomerName", "Car"]].iloc[0]))
            row = df[df["BookingID"] == bid].iloc[0]
            c = st.columns(4)
            c[0].metric("Net price", pkr_short(row["NetPrice"]))
            c[1].metric("Balance", pkr_short(row["Balance"]))
            c[2].metric("Status", row["BookingStatus"])
            c[3].metric("Delivery", "-" if row["DeliveryDate"] is None else str(row["DeliveryDate"]))
            if user["role"] == "Sales Consultant":
                st.caption("Payment details are kept by the Finance team (no database access for sales).")
            else:
                st.markdown("**Payment history**")
                show_table(load(bs.booking_payments, user, bid), money=["Amount"])
    if "Deliver vehicle" in shown:
        with shown["Deliver vehicle"]:
            ready = df[(df["BookingStatus"] == "Confirmed") & (df["Balance"] <= 0)] if not df.empty else df
            if ready.empty:
                st.info("No fully paid booking is waiting for delivery.")
            else:
                with st.form("deliver"):
                    bid = st.selectbox("Fully paid booking", ready["BookingID"].astype(int).tolist(),
                                       format_func=lambda i: "#{} {} - {}".format(i, *ready.loc[ready.BookingID == i, ["CustomerName", "Car"]].iloc[0]))
                    if st.form_submit_button("Mark as delivered", type="primary"):
                        run_action(bs.deliver_vehicle, f"Booking {bid} delivered.", user, bid)


def _create(user):
    inquiries = load(bs.open_inquiries_for_booking, user)
    if inquiries.empty:
        st.info("There is no open inquiry to book.")
        return
    iid = st.selectbox("Inquiry", inquiries["InquiryID"].astype(int).tolist(), key="bk_inquiry",
                       format_func=lambda i: "#{} {} ({})".format(i, *inquiries.loc[inquiries.InquiryID == i, ["CustomerName", "InquiryStatus"]].iloc[0]))
    branch_id = int(inquiries.loc[inquiries.InquiryID == iid, "BranchID"].iloc[0])
    cars = load(bs.available_vehicles, user, branch_id)
    if cars.empty:
        st.warning("No available car in this inquiry's branch.")
        return
    with st.form("create_booking"):
        vid = st.selectbox("Available car (same branch)", cars["VehicleID"].astype(int).tolist(),
                           format_func=lambda i: "{} {} {} {} - {}".format(
                               *cars.loc[cars.VehicleID == i, ["Make", "ModelName", "Variant", "Colour"]].iloc[0],
                               pkr(cars.loc[cars.VehicleID == i, "SellingPrice"].iloc[0])))
        c1, c2, c3 = st.columns(3)
        discount = c1.number_input("Discount (PKR)", 0.0, step=5000.0)
        advance = c2.number_input("Booking advance (PKR)", 0.0, step=100000.0)
        method = c3.selectbox("Advance payment method", bs.PAYMENT_METHODS)
        st.caption("A discount above your limit needs a Discount approval request after the booking.")
        if st.form_submit_button("Confirm booking", type="primary"):
            run_action(bs.create_booking, lambda b: f"Booking {b} created. The car is now Reserved.",
                       user, iid, vid, discount, advance, method)
