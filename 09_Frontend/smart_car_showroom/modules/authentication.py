"""Login and logout pages."""
import streamlit as st

from services.auth_service import login
from services.database_service import DatabaseError


def login_page():
    st.title("Smart Car Showroom")
    st.caption("Management Information System · please log in")
    left, _ = st.columns([1, 1])
    with left:
        with st.form("login_form"):
            username = st.text_input("Username")
            password = st.text_input("Password", type="password")
            submitted = st.form_submit_button("Log in", type="primary")
        if submitted:
            try:
                user = login(username, password)
            except DatabaseError as error:
                st.error(f"Cannot reach the database: {error}")
                return
            if user is None:
                # the same message for a wrong username or password, so usernames cannot be guessed
                st.error("Invalid username or password.")
            else:
                st.session_state["user"] = user
                st.rerun()


def logout():
    st.session_state.clear()
    st.rerun()


def guard(page_function, roles):
    """Second check on every page: even if someone types the URL of a page that is not in
    their menu, the page does not run for a role that is not allowed."""
    def wrapped():
        user = st.session_state.get("user")
        if user is None or user["role"] not in roles:
            st.error("Unauthorized: your role cannot open this page.")
            st.stop()
        page_function()
    wrapped.__name__ = page_function.__name__
    return wrapped
