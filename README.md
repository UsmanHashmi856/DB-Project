# Smart Car Showroom Management System

Database Systems semester project · **DBMS: Microsoft SQL Server 2022** · Frontend: Python 3 + Streamlit (pyodbc)

## Group members

| Name | Roll number |
|---|---|
| Ahmed Saeed | 24I-2005 |
| Usman Hashmi | 24K-2014 |
| M Asif Iqbal | 24I-2002 |

## Folder contents

| Folder | Contents |
|---|---|
| 01_ERD | ERD in Chen notation: ERD.drawio (editable), ERD.png, ERD.pdf |
| 02_Schema | Relational_Schema.pdf: all 23 tables with data types, PK, FK and constraints |
| 03_Normalization | Normalization.pdf: functional dependencies and 1NF → 2NF → 3NF / BCNF steps |
| 04_SQL | ddl.sql (tables + constraints), dml.sql (sample data), queries.sql (CRUD + module queries), large_dataset.sql (100,000+ rows for performance tests), rbac.sql (logins, roles, GRANT / DENY), real outputs (*_output.txt) |
| 05_Transactions | transactions.sql (stored procedures), transactions_demo.sql, concurrency_session1/2.sql (two SSMS windows), Transactions_Report.pdf, screenshots/ of the real output |
| 06_Triggers | triggers.sql (9 triggers), triggers_test.sql (13 use cases), Triggers_Report.pdf |
| 07_Views | views.sql (10 views), view_latency_test.sql, View_Latency_Report.pdf |
| 08_Indexing | indexes.sql, indexing_experiments.sql, Indexing_Report.pdf |
| 09_Frontend | smart_car_showroom/ (Streamlit source code + its README), screenshots/, Test_Cases.pdf (51 integration tests with real results) |
| 10_Design_Rationale | Design_Rationale.pdf |
| 11_MIS_Reports | Report_Queries.sql, its output, and screenshots of the MIS report pages (filters and drill-down) |

Every *_output.txt file is the real output of running the script on SQL Server 2022.

## Setup and run

### 1. Database (SSMS)

1. Enable **SQL Server and Windows Authentication mode** (server Properties → Security) and restart the SQL Server service. This is needed for the per-role SQL logins.
2. Open and run (F5) these scripts in this order:

   1. `04_SQL/ddl.sql`
   2. `04_SQL/dml.sql`
   3. `06_Triggers/triggers.sql`
   4. `05_Transactions/transactions.sql`
   5. `07_Views/views.sql`
   6. `04_SQL/rbac.sql`
   7. `08_Indexing/indexes.sql`

3. Optional demonstrations: `04_SQL/queries.sql`, `05_Transactions/transactions_demo.sql`, `06_Triggers/triggers_test.sql`, the two concurrency windows, and `11_MIS_Reports/Report_Queries.sql`.
4. Performance tests: run `04_SQL/large_dataset.sql`, then `08_Indexing/indexing_experiments.sql` and `07_Views/view_latency_test.sql`. To go back to the small demo data, run steps 1 to 7 again.

### 2. Streamlit app

Needs Python 3.11+ and **ODBC Driver 18 for SQL Server**.

```bash
cd 09_Frontend/smart_car_showroom
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env        # set DB_SERVER, e.g. localhost or localhost\SQLEXPRESS
streamlit run app.py
```

Open http://localhost:8501. More details are in `09_Frontend/smart_car_showroom/README.md`.

## Login credentials

### Application users (Streamlit login page)

| Role | Username | Password |
|---|---|---|
| Administrator | admin | Admin@123 |
| Sales Consultant | hamza.tariq (Lahore), bilal.ahmed (Islamabad), ... | Sales@123 |
| Workshop Manager | imran.qureshi | Workshop@123 |
| Inventory Manager | nadia.hussain | Inventory@123 |
| Finance Officer | saad.akhtar | Finance@123 |

### SQL Server logins (created by rbac.sql, used by the app through .env)

| Database role | SQL login | Password |
|---|---|---|
| Admin_Role | app_admin | Admin#Login2026 |
| Sales_Role | app_sales | Sales#Login2026 |
| Workshop_Role | app_workshop | Workshop#Login2026 |
| Inventory_Role | app_inventory | Inventory#Login2026 |
| Finance_Role | app_finance | Finance#Login2026 |
| Login_Role (login page only) | app_login | Login#Only2026 |

These are demo passwords for the university project.

## Demo

A live demonstration of the full flow (inquiry → test drive → booking → payment → delivery → service) will be shown in the viva.
