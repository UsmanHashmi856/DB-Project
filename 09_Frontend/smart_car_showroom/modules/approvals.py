"""Approval workflow page. Every role can submit the request types it is allowed to;
Admin and Finance decide them. The request only takes effect after approval."""
import streamlit as st

from modules.ui import current_user, load, pkr, run_action, show_flash, show_table
from services import approval_service as aps
from services.booking_service import list_bookings
from services.database_service import fetch_df
from services.inventory_service import branches


def approvals_page():
    user = current_user()
    st.title("Approvals")
    show_flash()
    tabs = []
    if user["role"] in aps.CAN_DECIDE:
        tabs += ["Pending decisions", "All requests"]
    tabs += ["Submit request", "My requests"]
    shown = dict(zip(tabs, st.tabs(tabs)))

    if "Pending decisions" in shown:
        with shown["Pending decisions"]:
            _decide(user)
        with shown["All requests"]:
            status = st.selectbox("Status", [None, "Pending", "Approved", "Rejected"], format_func=lambda x: "All" if x is None else x)
            df = load(aps.all_requests, user, status)
            show_table(df, money=["Amount"])
            if user["role"] == "Administrator" and not df.empty:
                rid = st.selectbox("Show history of request", df["RequestID"].astype(int).tolist())
                show_table(load(aps.history, user, rid))
    with shown["Submit request"]:
        _submit(user)
    with shown["My requests"]:
        show_table(load(aps.my_requests, user), money=["Amount"])


def _decide(user):
    st.caption("You can decide: " + ", ".join(aps.CAN_DECIDE[user["role"]]))
    df = load(aps.pending_requests, user)
    show_table(df, money=["Amount"])
    if df.empty:
        return
    with st.form("decide_form"):
        rid = st.selectbox("Request", df["RequestID"].astype(int).tolist(),
                           format_func=lambda i: "#{} {} by {}".format(i, *df.loc[df.RequestID == i, ["RequestType", "RequestedBy"]].iloc[0]))
        decision = st.radio("Decision", ["Approved", "Rejected"], horizontal=True)
        remarks = st.text_input("Remarks")
        if st.form_submit_button("Save decision", type="primary"):
            run_action(aps.decide, f"Request {rid} {decision.lower()}.", user, rid, decision, remarks)


def _submit(user):
    allowed = aps.CAN_SUBMIT.get(user["role"], [])
    rtype = st.selectbox("Request type", allowed)
    with st.form("submit_form"):
        args = {}
        if rtype in ("Discount", "Refund"):
            bk = load(list_bookings, user, "Confirmed")
            if bk.empty:
                st.info("No confirmed booking.")
            else:
                args["booking_id"] = st.selectbox("Booking", bk["BookingID"].astype(int).tolist(),
                                                  format_func=lambda i: "#{} {} - {} (net {})".format(
                                                      i, *bk.loc[bk.BookingID == i, ["CustomerName", "Car"]].iloc[0],
                                                      pkr(bk.loc[bk.BookingID == i, "NetPrice"].iloc[0])))
            label = "Total discount wanted (PKR)" if rtype == "Discount" else "Refund amount (PKR)"
            args["amount"] = st.number_input(label, 0.0, step=5000.0)
        elif rtype == "Vehicle Transfer":
            cars = load(fetch_df, user, """SELECT VehicleID, Make, ModelName, Colour, BranchName, BranchID
                                           FROM Available_Vehicles_View ORDER BY BranchID, Make""")
            br = load(branches, user)
            args["vehicle_id"] = st.selectbox("Available car", cars["VehicleID"].astype(int).tolist(),
                                              format_func=lambda i: "#{} {} {} {} ({})".format(
                                                  i, *cars.loc[cars.VehicleID == i, ["Make", "ModelName", "Colour", "BranchName"]].iloc[0]))
            args["to_branch_id"] = st.selectbox("Move to branch", br["BranchID"].astype(int).tolist(),
                                                format_func=lambda i: br.loc[br.BranchID == i, "BranchName"].iloc[0])
        elif rtype == "Procurement":
            stock = load(fetch_df, user, """SELECT ps.StockID, p.PartName, ps.BranchID, ps.Quantity, ps.ReorderLevel, p.UnitPrice
                                            FROM Part_Stock ps JOIN Parts p ON p.PartID = ps.PartID
                                            WHERE ps.BranchID = ISNULL(?, ps.BranchID)
                                            ORDER BY CASE WHEN ps.Quantity <= ps.ReorderLevel THEN 0 ELSE 1 END, p.PartName""",
                         (None if user["role"] in ("Administrator", "Finance Officer") else user["branch_id"],))
            args["stock_id"] = st.selectbox("Part stock", stock["StockID"].astype(int).tolist(),
                                            format_func=lambda i: "{} - branch {} (qty {}, reorder at {})".format(
                                                *stock.loc[stock.StockID == i, ["PartName", "BranchID", "Quantity", "ReorderLevel"]].iloc[0]))
            args["quantity"] = int(st.number_input("Quantity to buy", 1, 10000, 10))
            args["amount"] = st.number_input("Estimated cost (PKR)", 0.0, step=1000.0) or None
        reason = st.text_area("Reason", max_chars=300)
        if st.form_submit_button("Submit request", type="primary"):
            if rtype in ("Discount", "Refund") and not args.get("amount"):
                st.error("Enter the amount.")
            else:
                run_action(aps.submit_request, lambda r: f"Request {r} submitted. It waits for approval.",
                           user, rtype, reason=reason, **args)
