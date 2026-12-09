# Smart Car Showroom – Streamlit Application

Frontend of the Smart Car Showroom Management System. It is written in Python with Streamlit
and talks to Microsoft SQL Server through **pyodbc**.

## 1. Requirements

- Windows 10/11 with **SQL Server 2019 or 2022** (Express or Developer) and SSMS
- **ODBC Driver 18 for SQL Server** (or 17, then change `DB_DRIVER` in `.env`)
- **Python 3.11 or newer**

## 2. Create the database

Open SSMS, connect as an administrator (sa or your Windows account), and run these files in order:

| # | File | What it does |
|---|---|---|
| 1 | `04_SQL/ddl.sql` | creates SmartCarShowroomDB and the 23 tables with constraints |
| 2 | `04_SQL/dml.sql` | demo data |
| 3 | `06_Triggers/triggers.sql` | 9 triggers |
| 4 | `05_Transactions/transactions.sql` | stored procedures and fn_BookingBalance |
| 5 | `07_Views/views.sql` | 10 views |
| 6 | `04_SQL/rbac.sql` | SQL logins, users, roles, GRANT / DENY |
| 7 | `08_Indexing/indexes.sql` | nonclustered indexes |

`rbac.sql` creates the SQL logins, so **SQL Server Authentication must be enabled**
(SSMS → server Properties → Security → "SQL Server and Windows Authentication mode", then restart the service).

## 3. Install and run the app

```bash
cd smart_car_showroom
python -m venv venv
venv\Scripts\activate            # on Windows
pip install -r requirements.txt
copy .env.example .env           # then check DB_SERVER (e.g. localhost\SQLEXPRESS)
streamlit run app.py
```

The browser opens at http://localhost:8501.

`DB_AUTH=sql` (recommended) uses a different SQL login for each role, so SQL Server also enforces
the permissions. `DB_AUTH=windows` uses your Windows account for everything (easier, but then
only the Python checks protect the data).

## 4. Demo accounts

| Role | Username | Password | Branch |
|---|---|---|---|
| Administrator | admin | Admin@123 | Head office |
| Sales Consultant | hamza.tariq | Sales@123 | Lahore |
| Sales Consultant | bilal.ahmed | Sales@123 | Islamabad |
| Workshop Manager | imran.qureshi | Workshop@123 | Lahore |
| Inventory Manager | nadia.hussain | Inventory@123 | Lahore |
| Finance Officer | saad.akhtar | Finance@123 | Lahore |

All other consultants also use `Sales@123`. Passwords are stored as **bcrypt** hashes.

## 5. Folder structure

```
smart_car_showroom/
├── app.py                  login, role-based navigation, logout
├── config/database.py      connection string from environment variables
├── services/               backend functions (SQL + permission checks)
│   ├── database_service.py fetch_df, execute, run_procedure, transaction
│   ├── auth_service.py     login (sp_GetLoginUser + bcrypt), require_role
│   ├── booking_service.py  sp_CreateBooking, sp_DeliverVehicle
│   ├── payment_service.py  sp_RecordPayment, invoices, expenses
│   ├── reporting_service.py MIS report queries
│   ├── customer_service.py customers, inquiries, activities, test drives
│   ├── inventory_service.py vehicles, car models, parts, stock
│   ├── workshop_service.py workshops, service jobs, sp_IssueParts
│   ├── approval_service.py sp_SubmitApproval, sp_ProcessApproval
│   └── user_service.py     users, branches, consultants, audit logs
├── modules/                one file per page (Streamlit UI only)
├── tests/                  pytest integration tests against SQL Server
├── .streamlit/config.toml  dark theme
├── requirements.txt
└── .env.example
```

The SQL scripts are kept in the numbered submission folders (04_SQL, 05_Transactions, ...) instead of a
`database/` folder inside the app, so there is only one copy of each script.

## 6. Security in two layers

1. **Application level.** The menu only shows the pages of the user's role. Every page is wrapped by
   `guard()`, so typing the URL of another page shows "Unauthorized". Every service function that
   changes data calls `require_role()` first. Sales consultants only see their own leads, and
   workshop / inventory managers work with their own branch.
2. **Database level.** Each role connects with its own SQL login (`app_sales`, `app_finance`, ...),
   so the GRANT / DENY rules in `rbac.sql` apply. For example the sales login cannot read the
   `Vehicles` table (purchase cost), only `Available_Vehicles_View` and `Vehicle_Basic_View`.
   The login page uses `app_login`, which can only run `sp_GetLoginUser`.

All SQL uses `?` parameters. No user input is ever joined into a SQL string.

## 7. Running the tests

With the database installed and `.env` filled in:

```bash
python -m pytest tests -v
```

The tests add their own test rows, so run `ddl.sql` ... `indexes.sql` again afterwards if you
want clean demo data.
