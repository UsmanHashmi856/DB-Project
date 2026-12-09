"""Spare parts inventory: parts registration, stock per branch, stock alerts, movements."""
import streamlit as st

from modules.ui import current_user, load, run_action, show_flash, show_table
from services import inventory_service as inv


def inventory_page():
    user = current_user()
    st.title("Parts Inventory")
    show_flash()
    br = load(inv.branches, user)
    own = user["branch_id"] if user["role"] == "Inventory Manager" else None

    _stock_alerts(user, own)

    b = st.selectbox("Branch", [None] + br["BranchID"].tolist(),
                     index=(br["BranchID"].tolist().index(own) + 1) if own in br["BranchID"].tolist() else 0,
                     format_func=lambda i: "All" if i is None else br.loc[br.BranchID == i, "BranchName"].iloc[0])
    stock = load(inv.part_stock, user, b)
    show_table(stock.drop(columns=["BranchID", "PartID"], errors="ignore"), money=["UnitPrice", "StockValue"], height=320)

    reg_tab, branch_tab, move_tab, hist_tab = st.tabs(["Register part", "Stock in another branch", "Return / adjustment", "Movements"])
    with reg_tab:
        with st.form("register_part", clear_on_submit=True):
            c1, c2, c3 = st.columns(3)
            number = c1.text_input("Part number")
            name = c2.text_input("Part name")
            category = c3.selectbox("Category", ["Spare Part", "Accessory"])
            price = c1.number_input("Unit price (PKR)", 0.0, step=100.0)
            acc_type = c2.selectbox("Accessory type (accessories only)", inv.ACCESSORY_TYPES)
            warranty = c3.number_input("Warranty months (accessories only)", 0, 60, 0)
            branch_id = c1.selectbox("Branch", br["BranchID"].tolist(),
                                     index=br["BranchID"].tolist().index(own) if own in br["BranchID"].tolist() else 0,
                                     format_func=lambda i: br.loc[br.BranchID == i, "BranchName"].iloc[0])
            qty = c2.number_input("Opening quantity", 0, 100000, 0)
            reorder = c3.number_input("Reorder level", 0, 10000, 5)
            if st.form_submit_button("Register part", type="primary"):
                run_action(inv.register_part, lambda p: f"Part registered with ID {p}.", user, number, name, category,
                           price, acc_type, warranty, branch_id, qty, reorder)
    with branch_tab:
        parts = load(inv.parts, user)
        with st.form("stock_row"):
            c1, c2, c3 = st.columns(3)
            pid = c1.selectbox("Part", parts["PartID"].tolist(),
                               format_func=lambda i: "{} ({})".format(*parts.loc[parts.PartID == i, ["PartName", "PartNumber"]].iloc[0]))
            branch_id = c2.selectbox("Branch", br["BranchID"].tolist(), key="sr_branch",
                                     format_func=lambda i: br.loc[br.BranchID == i, "BranchName"].iloc[0])
            reorder = c3.number_input("Reorder level", 0, 10000, 5, key="sr_reorder")
            st.caption("Starts at quantity 0. Stock is added through an approved procurement request.")
            if st.form_submit_button("Add stock row"):
                run_action(inv.add_stock_row, "Stock row added.", user, pid, branch_id, reorder)
    with move_tab:
        if stock.empty:
            st.info("No stock rows.")
        else:
            with st.form("movement"):
                c1, c2, c3 = st.columns(3)
                sid = c1.selectbox("Stock row", stock["StockID"].astype(int).tolist(),
                                   format_func=lambda i: "{} - {} (qty {})".format(*stock.loc[stock.StockID == i, ["PartName", "BranchName", "Quantity"]].iloc[0]))
                ttype = c2.selectbox("Type", ["Return", "Adjustment"], help="Return adds stock, Adjustment removes stock (damaged / lost).")
                qty = c3.number_input("Quantity", 1, 10000, 1)
                remarks = st.text_input("Remarks")
                if st.form_submit_button("Save movement", type="primary"):
                    run_action(inv.record_stock_movement, "Stock updated by the database trigger.", user, sid, ttype, qty, remarks)
    with hist_tab:
        show_table(load(inv.stock_movements, user, b))


@st.fragment(run_every=15)
def _stock_alerts(user, branch_id):
    """Re-runs every 15 seconds on its own, so new low-stock alerts appear without reloading."""
    low = load(inv.low_stock, user, branch_id)
    if low.empty:
        st.success("Stock alerts: no part is at or below its reorder level.")
    else:
        st.warning(f"Stock alerts: {len(low)} part stock rows are at or below the reorder level.")
        with st.expander("Show low-stock parts"):
            show_table(low)
