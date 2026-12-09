"""Database connection settings.

All settings come from environment variables (or a .env file), so no password is written
in the code. Two ways to log in to SQL Server are supported:

* DB_AUTH=sql      - SQL Server Authentication. The app uses a different SQL login for each
                     role (app_admin, app_sales, ...), created by 04_SQL/rbac.sql. This way
                     the database itself also enforces the role permissions.
* DB_AUTH=windows  - Windows Authentication (Trusted_Connection). Easier on a home PC, but
                     then every role uses your own Windows account, so only the checks in
                     the Python code protect the data.
"""
import os

import pyodbc
from dotenv import load_dotenv

load_dotenv()

# Every call opens a fresh connection. With ODBC connection pooling a re-used connection can
# keep the autocommit setting of its last user, which once left a transaction open in testing.
pyodbc.pooling = False

# application role -> the part of the environment variable name for its SQL login
ROLE_ACCOUNTS = {
    "Administrator": "ADMIN",
    "Sales Consultant": "SALES",
    "Workshop Manager": "WORKSHOP",
    "Inventory Manager": "INVENTORY",
    "Finance Officer": "FINANCE",
    "Login": "LOGIN",
}


def _quote(value):
    # values with special characters must be written as {value} in an ODBC string
    return "{" + value.replace("}", "}}") + "}"


def build_connection_string(role):
    driver = os.getenv("DB_DRIVER", "ODBC Driver 18 for SQL Server")
    server = os.getenv("DB_SERVER", "localhost")
    database = os.getenv("DB_NAME", "SmartCarShowroomDB")
    auth = os.getenv("DB_AUTH", "sql").lower()
    trust_cert = os.getenv("DB_TRUST_SERVER_CERTIFICATE", "yes")

    parts = [
        f"DRIVER={{{driver}}}",
        f"SERVER={server}",
        f"DATABASE={database}",
        f"TrustServerCertificate={trust_cert}",
    ]

    if auth == "windows":
        parts.append("Trusted_Connection=yes")
    else:
        key = ROLE_ACCOUNTS.get(role)
        if key is None:
            raise ValueError(f"Unknown role: {role}")
        user = os.getenv(f"DB_USER_{key}")
        password = os.getenv(f"DB_PASSWORD_{key}")
        if not user or not password:
            raise RuntimeError(f"DB_USER_{key} and DB_PASSWORD_{key} must be set in the .env file.")
        parts.append(f"UID={_quote(user)}")
        parts.append(f"PWD={_quote(password)}")

    return ";".join(parts) + ";"


def get_connection(role, autocommit=True):
    """Open a new connection for the given application role.

    autocommit=True is used for single statements and for stored procedures, because the
    procedures start and commit their own transaction. autocommit=False is used when the
    Python code itself runs several statements as one transaction."""
    conn = pyodbc.connect(build_connection_string(role), timeout=10, autocommit=autocommit)
    conn.autocommit = autocommit      # set it explicitly in both cases
    return conn
