"""Shared fixtures. The tests run against the real SmartCarShowroomDB (after ddl, dml,
triggers, transactions, views, rbac and indexes are installed) using the role logins
from the .env file. Each test creates the rows it needs, so the order does not matter."""
import os
import random
import sys

import pytest

APP_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, APP_DIR)
os.chdir(APP_DIR)

from services.auth_service import login  # noqa: E402

DEMO = {
    "admin": ("admin", "Admin@123"),
    "sales": ("hamza.tariq", "Sales@123"),
    "sales2": ("ayesha.malik", "Sales@123"),
    "workshop": ("imran.qureshi", "Workshop@123"),
    "inventory": ("nadia.hussain", "Inventory@123"),
    "finance": ("saad.akhtar", "Finance@123"),
}


@pytest.fixture(scope="session")
def users():
    return {key: login(*cred) for key, cred in DEMO.items()}


def unique_digits(n):
    return "".join(random.choice("0123456789") for _ in range(n))


def new_cnic():
    return f"{unique_digits(5)}-{unique_digits(7)}-{unique_digits(1)}"


def new_phone():
    return "0300" + unique_digits(7)


def new_vin():
    return "TST" + "".join(random.choice("ABCDEFGHJKLMNPRSTUVWXYZ0123456789") for _ in range(14))
