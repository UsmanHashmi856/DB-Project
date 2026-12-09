"""Login and permission checks (application level)."""
import bcrypt

from services.database_service import DatabaseError, fetch_one

ROLES = ["Administrator", "Sales Consultant", "Workshop Manager", "Inventory Manager", "Finance Officer"]

# the login page uses its own SQL login that can only run sp_GetLoginUser
LOGIN_USER = {"role": "Login", "user_id": None}


def hash_password(password):
    return bcrypt.hashpw(password.encode("utf-8"), bcrypt.gensalt(rounds=10)).decode("utf-8")


def login(username, password):
    """Return the user dict if the username and password are correct, otherwise None."""
    username = (username or "").strip()
    if not username or not password:
        return None

    row = fetch_one(LOGIN_USER, "EXEC sp_GetLoginUser @p_Username = ?", (username,))
    if row is None or not bool(row["IsActive"]):
        return None

    if not bcrypt.checkpw(password.encode("utf-8"), row["PasswordHash"].encode("utf-8")):
        return None

    return {
        "user_id": int(row["UserID"]),
        "full_name": row["FullName"],
        "username": row["Username"],
        "role": row["RoleName"],
        "branch_id": None if row["BranchID"] is None else int(row["BranchID"]),
        "branch_name": row["BranchName"] or "Head Office",
        "consultant_id": None if row["ConsultantID"] is None else int(row["ConsultantID"]),
    }


def has_role(user, *roles):
    return user is not None and user["role"] in roles


def require_role(user, *roles):
    """Backend check used by every service function that changes data."""
    if not has_role(user, *roles):
        raise PermissionError("You are not allowed to do this.")


__all__ = ["ROLES", "DatabaseError", "hash_password", "login", "has_role", "require_role"]
