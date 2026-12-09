"""Small helpers shared by the pages (tables, money format, error messages)."""
from datetime import date, timedelta

import pandas as pd
import plotly.express as px
import streamlit as st

from services.database_service import DatabaseError

ACCENT = "#22c55e"
CHART_COLOURS = ["#22c55e", "#38bdf8", "#f59e0b", "#f43f5e", "#a78bfa", "#14b8a6", "#eab308"]


def current_user():
    return st.session_state.get("user")


def pkr(value):
    if value is None or (isinstance(value, float) and pd.isna(value)):
        return "PKR 0"
    return f"PKR {float(value):,.0f}"


def pkr_short(value):
    """Short money text for KPI cards, e.g. PKR 45.2M."""
    value = 0 if value is None or (isinstance(value, float) and pd.isna(value)) else float(value)
    for limit, suffix in ((1e9, "B"), (1e6, "M"), (1e3, "K")):
        if abs(value) >= limit:
            return f"PKR {value / limit:,.1f}{suffix}"
    return f"PKR {value:,.0f}"


def _short_labels(df, column):
    """'Lahore Gulberg Showroom' -> 'Lahore Gulberg' so chart labels stay readable."""
    if isinstance(column, str) and column in df.columns and pd.api.types.is_string_dtype(df[column]):
        df = df.copy()
        df[column] = df[column].astype(str).str.replace(" Showroom", "", regex=False)
    return df


def show_table(df, money=(), height=None, key=None):
    """Data table with money columns formatted as PKR."""
    if df is None or df.empty:
        st.info("No records found.")
        return
    config = {col: st.column_config.NumberColumn(col, format="localized") for col in money if col in df.columns}
    for col in df.columns:
        if df[col].dtype == bool or col.startswith("Is"):
            config.setdefault(col, st.column_config.CheckboxColumn(col))
    kwargs = {"hide_index": True, "width": "stretch", "column_config": config}
    if height and len(df) > height // 35:     # fixed height only for long tables
        kwargs["height"] = height
    if key:
        kwargs["key"] = key
    st.dataframe(df, **kwargs)


def run_action(action, success_message, *args, **kwargs):
    """Call a service function and show a clear success or error message.
    Returns the function's result, or None if it failed."""
    try:
        result = action(*args, **kwargs)
    except PermissionError as error:
        st.error(f"Not allowed: {error}")
    except (DatabaseError, ValueError) as error:
        st.error(str(error))
    else:
        message = success_message(result) if callable(success_message) else success_message
        st.session_state["flash"] = message
        st.rerun()
    return None


def show_flash():
    """Show the success message saved before the last st.rerun()."""
    message = st.session_state.pop("flash", None)
    if message:
        st.success(message)


def load(query, *args, **kwargs):
    """Run a read function and show the database error instead of crashing the page."""
    try:
        return query(*args, **kwargs)
    except (DatabaseError, PermissionError) as error:
        st.error(str(error))
        return pd.DataFrame()


def date_range(key, days=365):
    c1, c2 = st.columns(2)
    start = c1.date_input("From", date.today() - timedelta(days=days), key=f"{key}_from")
    end = c2.date_input("To", date.today(), key=f"{key}_to")
    return start, end


def options(df, id_col, label_func):
    """(ids, labels dict) for a selectbox built from a DataFrame."""
    ids = df[id_col].astype(int).tolist() if not df.empty else []
    labels = {int(row[id_col]): label_func(row) for _, row in df.iterrows()}
    return ids, labels


def bar(df, x, y, title, color=None, orientation="v"):
    df = _short_labels(df, x if orientation == "v" else y)
    fig = px.bar(df, x=x, y=y, title=title, color=color, orientation=orientation, barmode="group",
                 color_discrete_sequence=CHART_COLOURS, template="plotly_dark")
    if orientation == "v":
        fig.update_xaxes(type="category")
    fig.update_layout(margin=dict(l=10, r=10, t=40, b=10), height=330)
    st.plotly_chart(fig, width="stretch")


def pie(df, names, values, title):
    fig = px.pie(df, names=names, values=values, title=title, hole=0.45,
                 color_discrete_sequence=CHART_COLOURS, template="plotly_dark")
    fig.update_traces(textposition="inside")
    fig.update_layout(uniformtext_minsize=11, uniformtext_mode="hide")
    fig.update_layout(margin=dict(l=10, r=10, t=40, b=10), height=330)
    st.plotly_chart(fig, width="stretch")


def line(df, x, y, title, color=None):
    fig = px.line(df, x=x, y=y, title=title, color=color, markers=True,
                  color_discrete_sequence=CHART_COLOURS, template="plotly_dark")
    fig.update_xaxes(type="category")     # months like 2026-09 are labels, not dates
    fig.update_layout(margin=dict(l=10, r=10, t=40, b=10), height=330)
    st.plotly_chart(fig, width="stretch")
