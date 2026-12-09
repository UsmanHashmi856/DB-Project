"""Reusable database functions.

Every function opens a connection, tells SQL Server which application user is working
(SESSION_CONTEXT, read by the audit triggers), runs a parameterized statement and closes
the connection again. Values are always passed as ? parameters and never joined into the
SQL text, so user input cannot change the query (no SQL injection).
"""
import re
from contextlib import contextmanager
from decimal import Decimal

import pandas as pd
import pyodbc

from config.database import get_connection


class DatabaseError(Exception):
    """An error from SQL Server, with a short message that can be shown to the user."""


def clean_error(error):
    """Keep only the readable part of a pyodbc error, e.g. 'Error: not enough parts in stock.'"""
    text = str(error.args[1]) if len(error.args) > 1 else str(error)
    if "[SQL Server]" in text:
        text = text.split("[SQL Server]")[1]
    text = re.sub(r"\s*\(\d+\)\s*(\(SQL\w+\))?.*$", "", text, flags=re.S)
    if "UQ_Vehicles_VIN" in text:
        return "Error: a vehicle with this VIN already exists."
    if "UQ_Customers_CNIC" in text:
        return "Error: a customer with this CNIC already exists."
    if "UQ_Customers_Phone" in text:
        return "Error: a customer with this phone number already exists."
    if "UQ_Users_Username" in text:
        return "Error: this username is already taken."
    if "UX_Bookings_ActiveVehicle" in text:
        return "Error: this vehicle already has an active booking."
    if "permission was denied" in text:
        return "Database permission denied: " + text
    return text.strip()


def _set_user(conn, user):
    if user.get("user_id"):
        conn.cursor().execute("EXEC sp_set_session_context @key = N'UserID', @value = ?", user["user_id"])


@contextmanager
def open_connection(user, autocommit=True):
    """Connection for the logged-in user's role. `user` is the dict made at login."""
    conn = get_connection(user["role"], autocommit=autocommit)
    try:
        _set_user(conn, user)
        yield conn
    finally:
        conn.close()


def _rows_to_df(cursor):
    columns = [col[0] for col in cursor.description]
    rows = [tuple(row) for row in cursor.fetchall()]
    df = pd.DataFrame.from_records(rows, columns=columns)
    # SQL DECIMAL arrives as Python Decimal objects; turn money columns into numbers for charts and sums
    for col in df.columns:
        if len(df) and any(isinstance(v, Decimal) for v in df[col].head(20)):
            df[col] = pd.to_numeric(df[col], errors="coerce")
    return df


def fetch_df(user, sql, params=()):
    """Run a SELECT and return the result as a pandas DataFrame."""
    try:
        with open_connection(user) as conn:
            cursor = conn.cursor()
            cursor.execute(sql, params)
            df = _rows_to_df(cursor)
            cursor.close()
            return df
    except pyodbc.Error as error:
        raise DatabaseError(clean_error(error)) from error


def fetch_one(user, sql, params=()):
    """Run a SELECT and return the first row as a pandas Series (or None)."""
    df = fetch_df(user, sql, params)
    return None if df.empty else df.iloc[0]


def fetch_value(user, sql, params=()):
    """Run a SELECT that returns a single value."""
    row = fetch_one(user, sql, params)
    return None if row is None else row.iloc[0]


def insert_and_get_id(user, sql, params=()):
    """Run one INSERT and return the new IDENTITY value (SCOPE_IDENTITY). OUTPUT inserted.ID
    is not used, because SQL Server does not allow it on tables that have triggers."""
    row = run_procedure(user, sql + "; SELECT CAST(SCOPE_IDENTITY() AS INT) AS NewID;", params)
    return int(row["NewID"])


def execute(user, sql, params=()):
    """Run one INSERT / UPDATE / DELETE. Returns the number of rows changed."""
    try:
        with open_connection(user) as conn:
            cursor = conn.cursor()
            cursor.execute(sql, params)
            count = cursor.rowcount
            cursor.close()
            return count
    except pyodbc.Error as error:
        raise DatabaseError(clean_error(error)) from error


def run_procedure(user, sql, params=()):
    """Run a stored procedure call, written as a small batch such as

        DECLARE @id INT;
        EXEC sp_CreateBooking @p_InquiryID = ?, ..., @p_BookingID = @id OUTPUT;
        SELECT @id AS BookingID;

    The procedure handles its own transaction (BEGIN TRY / COMMIT / ROLLBACK). All result
    sets are read, so an error raised inside the procedure is not missed. The last row
    returned (the OUTPUT values) is given back."""
    try:
        with open_connection(user) as conn:
            cursor = conn.cursor()
            cursor.execute("SET NOCOUNT ON; " + sql, params)
            row = None
            while True:
                if cursor.description is not None:
                    fetched = cursor.fetchall()
                    if fetched:
                        columns = [col[0] for col in cursor.description]
                        row = dict(zip(columns, fetched[-1]))
                if not cursor.nextset():
                    break
            cursor.close()
            return row
    except pyodbc.Error as error:
        raise DatabaseError(clean_error(error)) from error


@contextmanager
def transaction(user):
    """Several statements written in Python as one transaction:

        with transaction(user) as cur:
            cur.execute(...)
            cur.execute(...)

    COMMIT if every statement works, ROLLBACK if any of them fails."""
    try:
        with open_connection(user, autocommit=False) as conn:
            cursor = conn.cursor()
            try:
                yield cursor
                conn.commit()
            except Exception:
                conn.rollback()
                raise
            finally:
                cursor.close()
    except pyodbc.Error as error:
        raise DatabaseError(clean_error(error)) from error
