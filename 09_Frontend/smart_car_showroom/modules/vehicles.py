"""Vehicle inventory. Admin and Inventory Manager see full details (including purchase cost);
sales consultants only see Available_Vehicles_View, which has no cost or margin."""
from datetime import date

import streamlit as st

from modules.ui import current_user, load, run_action, show_flash, show_table
from services import inventory_service as inv
from services.booking_service import available_vehicles


def vehicles_page():
    user = current_user()
    if user["role"] == "Sales Consultant":
        return _available_only(user)
    st.title("Vehicles")
    show_flash()
    br = load(inv.branches, user)
    models = load(inv.car_models, user)

    c1, c2, c3, c4 = st.columns(4)
    text = c1.text_input("Search VIN / make / model")
    b = c2.selectbox("Branch", [None] + br["BranchID"].tolist(),
                     format_func=lambda i: "All" if i is None else br.loc[br.BranchID == i, "BranchName"].iloc[0])
    m = c3.selectbox("Model", [None] + models["CarModelID"].tolist(),
                     format_func=lambda i: "All" if i is None else models.loc[models.CarModelID == i, "ModelLabel"].iloc[0])
    s = c4.selectbox("Status", [None] + inv.VEHICLE_STATUSES, format_func=lambda x: "All" if x is None else x)
    df = load(inv.search_vehicles, user, b, m, s, text)
    st.caption(f"{len(df)} vehicles")
    show_table(df.drop(columns=["BranchID", "CarModelID"], errors="ignore"),
               money=["PurchaseCost", "SellingPrice", "TradeInValue"], height=360)

    add_tab, edit_tab, model_tab = st.tabs(["Add vehicle", "Edit vehicle", "Add car model"])
    with add_tab:
        with st.form("add_vehicle", clear_on_submit=True):
            c1, c2, c3 = st.columns(3)
            model_id = c1.selectbox("Car model", models["CarModelID"].tolist(),
                                    format_func=lambda i: models.loc[models.CarModelID == i, "ModelLabel"].iloc[0])
            branch_id = c2.selectbox("Branch", br["BranchID"].tolist(),
                                     index=br["BranchID"].tolist().index(user["branch_id"]) if user["branch_id"] in br["BranchID"].tolist() else 0,
                                     format_func=lambda i: br.loc[br.BranchID == i, "BranchName"].iloc[0])
            vin = c3.text_input("VIN / chassis number (17 characters)", max_chars=17)
            colour = c1.text_input("Colour")
            year = c2.number_input("Manufacturing year", 1990, date.today().year + 1, date.today().year)
            mileage = c3.number_input("Mileage (km)", 0, 999999, 0)
            cost = c1.number_input("Purchase cost (PKR)", 0.0, step=50000.0)
            price = c2.number_input("Selling price (PKR)", 0.0, step=50000.0)
            condition = c3.selectbox("Condition", inv.CONDITIONS)
            trade_in = c1.number_input("Trade-in value (only for Trade-In)", 0.0, step=50000.0)
            if st.form_submit_button("Add vehicle", type="primary"):
                run_action(inv.add_vehicle, lambda v: f"Vehicle added with ID {v}.", user, model_id, branch_id,
                           vin, colour, year, mileage, cost, price, condition, trade_in)
    with edit_tab:
        avail = df[df["VehicleStatus"] == "Available"] if not df.empty else df
        if avail.empty:
            st.info("No available vehicle in the list above. Reserved and sold cars cannot be edited.")
        else:
            vid = st.selectbox("Vehicle", avail["VehicleID"].astype(int).tolist(),
                               format_func=lambda i: "{} {} {} ({})".format(*avail.loc[avail.VehicleID == i, ["Make", "ModelName", "Colour", "VIN"]].iloc[0]))
            row = avail[avail["VehicleID"] == vid].iloc[0]
            with st.form("edit_vehicle"):
                c1, c2 = st.columns(2)
                colour = c1.text_input("Colour", row["Colour"])
                mileage = c2.number_input("Mileage", 0, 999999, int(row["Mileage"]))
                price = c1.number_input("Selling price", 1.0, value=float(row["SellingPrice"]), step=50000.0)
                condition = c2.selectbox("Condition", inv.CONDITIONS, inv.CONDITIONS.index(row["VehicleCondition"]))
                st.caption("Status changes come from bookings and payments. Branch changes need an approved transfer request.")
                if st.form_submit_button("Save", type="primary"):
                    run_action(inv.update_vehicle, "Vehicle updated.", user, vid, colour, mileage, price, condition)
    with model_tab:
        with st.form("add_model", clear_on_submit=True):
            c1, c2, c3 = st.columns(3)
            make = c1.text_input("Make")
            model = c2.text_input("Model")
            variant = c3.text_input("Variant")
            body = c1.selectbox("Body type", inv.BODY_TYPES)
            fuel = c2.selectbox("Fuel", inv.FUEL_TYPES)
            cc = c3.number_input("Engine CC", 1, 8000, 1300)
            if st.form_submit_button("Add model"):
                run_action(inv.add_car_model, "Car model added.", user, make, model, variant, body, fuel, cc)
        show_table(models.drop(columns=["ModelLabel"]), height=250)


def _available_only(user):
    st.title("Available Vehicles")
    st.caption("Cars that can be sold now. Purchase cost and margin are not shown to sales consultants.")
    br = load(inv.branches, user)
    choice = st.selectbox("Branch", [None] + br["BranchID"].tolist(), index=0,
                          format_func=lambda i: "All branches" if i is None else br.loc[br.BranchID == i, "BranchName"].iloc[0])
    df = load(available_vehicles, user, choice)
    text = st.text_input("Search make / model / colour")
    if text and not df.empty:
        mask = df[["Make", "ModelName", "Colour", "VIN"]].apply(lambda r: text.lower() in " ".join(map(str, r)).lower(), axis=1)
        df = df[mask]
    st.caption(f"{len(df)} cars")
    show_table(df.drop(columns=["BranchID"], errors="ignore"), money=["SellingPrice"])
