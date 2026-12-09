# Smart Car Showroom Management System

Database Systems semester project · **DBMS: Microsoft SQL Server 2022** · Frontend: Python 3 + Streamlit (pyodbc)

## Group members

| Name | Roll number |
|---|---|
| Usman Hashmi | 24K-2014 |
| Ahmed Saeed | 24I-2005 |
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



Smart Car Showroom Management System

An enterprise-style Car Showroom Management Information System built using Microsoft SQL Server 2022 and Python Streamlit.

The system manages showroom operations, including customer inquiries, vehicle inventory, sales, bookings, service workshops, financial transactions, approvals, and management reporting.

The project focuses on advanced database concepts such as ACID transactions, concurrency control, role-based access control, triggers, views, indexing, query optimization, and database-level automation.

Project Overview

This project was developed as part of a Database Systems semester project.

The objective was to design and implement a comprehensive management information system for a multi-branch automobile dealership.

The system integrates a relational database with a Python-based frontend to support different operational roles and business workflows.

It includes database-level automation, transaction handling, security controls, analytical reporting, and performance evaluation.

Key Features
Customer inquiry and booking management.
Sales consultant management and lead assignment.
Vehicle and inventory management.
Workshop and service job coordination.
Financial transaction management.
Role-Based Access Control (RBAC).
Approval-based workflows.
Secure database transactions with COMMIT and ROLLBACK.
Concurrency control and double-booking prevention.
Database triggers for automated operations.
Role-specific and reporting views.
Single-column and composite indexing.
Query performance analysis.
MIS reports and analytical dashboards.
Audit logging and activity tracking.
Streamlit-based graphical user interface.
Technologies Used
Technology	Purpose
Microsoft SQL Server 2022	Relational database management system
SQL Server Management Studio (SSMS)	Database administration and SQL execution
T-SQL	Database programming, queries, procedures and triggers
Python 3	Application backend
Streamlit	Frontend and interactive dashboards
pyodbc	Python-to-SQL Server connectivity
ODBC Driver 18	Database connectivity
GitHub	Source control and project documentation
System Modules
1. Customer Inquiry and Booking Management
Customer inquiry registration.
Showroom branch selection.
Inquiry type management.
Vehicle model and variant selection.
Lead status tracking.
Booking management.
Inquiry prioritization.
2. Sales Team Management
Sales consultant records.
Branch-based consultant assignments.
Consultant availability tracking.
Lead assignment.
Sales activity and performance tracking.
3. Vehicle and Inventory Management
New and used vehicle management.
Vehicle make, model, variant and colour records.
Chassis/VIN tracking.
Branch-wise inventory.
Vehicle reservation and allocation.
Spare parts and accessories management.
Stock availability and inventory tracking.
4. Service Workshop Management
Workshop and service job records.
Service status tracking.
Workshop coordination.
Service job management.
Urgent and warranty repair handling.
5. Financial Management
Vehicle sale payments.
Booking advances.
Financial transaction categorization.
Procurement and operational expenses.
Service billing.
Financial audit records.
6. Role-Based Access Control

The application supports different user roles with role-specific permissions and functionality.

Role	Responsibilities
Administrator	Overall system administration
Sales Consultant	Customer inquiries, bookings and sales
Workshop Manager	Workshop and service operations
Inventory Manager	Vehicle and parts inventory
Finance Officer	Payments and financial operations

Access control is implemented through application-level role checks and SQL Server database permissions.

7. Approval-Based Workflows

Critical operations follow an approval-based process.

Examples include:

Discount requests.
Inter-branch vehicle transfers.
Financial approvals.
Refund requests.
Procurement approvals.

Approval requests are tracked through pending, approved and rejected states, with approval history maintained.

Advanced Database Implementation

A major focus of this project is implementing important database concepts directly within SQL Server rather than relying entirely on application-level logic.

1. ACID Transactions and Concurrency Control

The system uses database transactions to ensure consistency across dependent operations.

Demonstrated workflows include:

Booking a vehicle and reserving its inventory.
Assigning a sales consultant and updating availability.
Recording payments and generating invoices.

The transaction implementation includes:

COMMIT operations.
ROLLBACK on failure.
Transaction handling through stored procedures.
Isolation-level considerations.
Concurrent transaction testing.
Prevention of conflicting vehicle bookings.

A double-booking scenario is tested using two separate SQL Server sessions attempting to book the same vehicle.

2. Database Triggers

The project includes nine database triggers for event-driven automation and business-rule enforcement.

Their use cases include:

Automatic stock updates.
Vehicle status changes.
Consultant availability updates.
Financial audit logging.
Prevention of invalid inventory operations.
Enforcement of important business rules.

The trigger implementation is supported by a separate testing script containing 13 use cases.

3. Database Views

The project includes ten SQL Server views.

Views are used for:

Role-specific data visibility.
Hiding sensitive financial information.
Simplifying complex queries.
Supporting reporting and dashboards.
Providing logical data abstraction.

The project also includes a performance comparison between views and direct base-table queries.

4. Indexing and Query Optimization

The indexing implementation includes single-column and composite indexes for frequently accessed attributes.

Examples include:

Showroom branch.
Vehicle make and model.
Vehicle status.
Inventory item type.
Transaction timestamps.

Performance evaluation includes:

Query execution time comparisons.
Execution plan analysis using EXPLAIN-equivalent SQL Server tools such as actual execution plans.
Indexed versus non-indexed query comparisons.
Insert and update overhead analysis.
Read and write performance trade-offs.
5. Normalization

The relational database design follows normalization principles.

The normalization documentation covers:

First Normal Form (1NF).
Second Normal Form (2NF).
Third Normal Form (3NF).
Boyce-Codd Normal Form (BCNF), where applicable.

Functional dependencies and normalization decisions are documented for the main database tables.

Database Design

The project includes a complete relational database design.

Supporting deliverables include:

Entity Relationship Diagram (ERD).
Relational schema.
Primary key and foreign key definitions.
Data types and constraints.
Entity relationships and cardinalities.
Normalization documentation.

The database contains 23 tables covering the major showroom operations.

Project Structure

The repository is organized according to the project's technical deliverables.

Directory	Contents
01_ERD/	Editable ERD, PNG and PDF
02_Schema/	Relational schema documentation
03_Normalization/	Functional dependencies and normalization steps
04_SQL/	DDL, DML, SQL queries, large dataset and RBAC scripts
05_Transactions/	Transaction procedures, demonstrations and concurrency tests
06_Triggers/	Trigger definitions, testing scripts and reports
07_Views/	SQL views and latency comparisons
08_Indexing/	Index definitions, experiments and performance reports
09_Frontend/	Streamlit application source, README and screenshots
10_Design_Rationale/	Database design and implementation justification
11_MIS_Reports/	Reporting queries, outputs and dashboard screenshots
Important SQL Files
File	Description
ddl.sql	Database tables, constraints and relationships
dml.sql	Sample data insertion
queries.sql	CRUD operations and module queries
large_dataset.sql	Large-scale sample dataset for performance testing
rbac.sql	SQL logins, roles and permissions
transactions.sql	Transaction procedures
triggers.sql	Database trigger implementations
views.sql	SQL view definitions
indexes.sql	Index creation scripts

The repository also includes actual SQL execution outputs in text files and supporting PDF reports.

Getting Started
Prerequisites
Microsoft SQL Server 2022.
SQL Server Management Studio (SSMS).
Python 3.11 or newer.
ODBC Driver 18 for SQL Server.
Git.
1. Clone the Repository
bash
git clone https://github.com/YOUR_USERNAME/smart-car-showroom-management.git
cd smart-car-showroom-management

2. Database Setup

Open SQL Server Management Studio and connect to your SQL Server instance.

Execute the following scripts in the specified order:

04_SQL/ddl.sql
04_SQL/dml.sql
06_Triggers/triggers.sql
05_Transactions/transactions.sql
07_Views/views.sql
04_SQL/rbac.sql
08_Indexing/indexes.sql

This creates the database structure, sample records, transaction procedures, triggers, views, permissions and indexes.

For the complete performance experiments, execute the large dataset script and the associated testing scripts.

Refer to the relevant project folders for additional execution instructions.

3. Frontend Setup

Navigate to the Streamlit application directory:

bash
cd 09_Frontend/smart_car_showroom


Create and activate a virtual environment:

bash
python -m venv venv


Windows:

powershell
venv\Scripts\activate


Install dependencies:

bash
pip install -r requirements.txt


Create your local environment configuration:

powershell
copy .env.example .env


Configure the database connection settings in .env, including the SQL Server instance name and required connection details.

Start the application:

bash
streamlit run app.py


Open the application in your browser:

http://localhost:8501

For additional setup details, see:

09_Frontend/smart_car_showroom/README.md

Demo Login Credentials

The application includes demonstration accounts for the different roles.

Role	Username	Password
Administrator	admin	Admin@123
Sales Consultant	hamza.tariq, bilal.ahmed and other seeded accounts	Sales@123
Workshop Manager	imran.qureshi	Workshop@123
Inventory Manager	nadia.hussain	Inventory@123
Finance Officer	saad.akhtar	Finance@123

Security note: These are demonstration credentials. Change them before any public deployment or use with real data.

SQL Server demonstration logins and their passwords are also defined in the RBAC implementation.

Do not publish actual database credentials or production passwords.

Testing and Validation

The project includes 51 integration test cases with recorded results.

Testing covers:

Authentication and role-based access.
Customer inquiry workflows.
Vehicle inventory operations.
Booking and transaction handling.
Financial operations.
Approval workflows.
Data validation.
Frontend and database integration.

Additional SQL testing scripts cover triggers, transactions, concurrency scenarios, views and indexing.

The repository includes actual execution outputs and supporting screenshots for the implemented tests.

Performance Evaluation

Database performance is evaluated using dedicated SQL scripts and reports.

The experiments include:

Query performance with and without indexes.
Single-column versus composite indexing.
View-based queries versus direct table queries.
Query execution plans.
Execution time comparisons.
Insert and update overhead.

A large dataset containing more than 100,000 records is included for performance experiments.

MIS Reports and Analytics

The system includes management reporting capabilities for:

Sales statistics by showroom branch and vehicle model.
Inventory utilization.
Stock ageing.
Lead response time.
Delivery time analysis.
Financial summaries.
Approval workflow reporting.

Supporting SQL queries, actual outputs and dashboard screenshots are available in 11_MIS_Reports/.

Security Considerations

The project incorporates database and application security mechanisms, including:

Role-Based Access Control.
SQL Server logins and database roles.
GRANT and DENY permissions.
Password-protected application login.
Role-specific data visibility.
Database constraints.
Transaction consistency.
Financial audit logging.
Input validation.

This is an academic project and has not undergone a comprehensive independent security audit.

Future Improvements

Potential improvements include:

Integration with a cloud-hosted database.
Real-time notifications.
Enhanced authentication and session management.
More extensive audit monitoring.
Automated database backups and recovery.
Improved concurrent transaction testing.
Additional analytical dashboards.
Mobile-friendly frontend enhancements.
Contributors
Name	Roll Number
Ahmed Saeed	24I-2005
Usman Hashmi	24K-2014
M Asif Iqbal	24I-2002
Academic Information

Project: Smart Car Showroom Management System

Course: Database Systems

DBMS: Microsoft SQL Server 2022

Backend: Python

Frontend: Streamlit

Database Programming: T-SQL

Connectivity: pyodbc

License

This project was developed as part of an academic university coursework submission.

Refer to the repository's LICENSE file for licensing terms.

## Demo

A live demonstration of the full flow (inquiry → test drive → booking → payment → delivery → service) will be shown in the viva.
