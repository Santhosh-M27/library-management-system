# Library Management System | SQL project report

The database tracks a catalogue, registered borrowers, and the issue and return of individual book copies. Its main invariant is that available copies plus outstanding loans equals the total copies for each title.

```mermaid
erDiagram
    BOOKS ||--o{ BOOK_TRANSACTIONS : records
    MEMBERS ||--o{ BOOK_TRANSACTIONS : borrows
    BOOKS {
        bigint id PK
        varchar isbn UK
        varchar title
        varchar author
        varchar category
        varchar publisher
        int total_copies
        int available_copies
    }
    MEMBERS {
        bigint id PK
        varchar email UK
        varchar name
        varchar phone
        date registration_date
        enum status
    }
    BOOK_TRANSACTIONS {
        bigint id PK
        bigint book_id FK
        bigint member_id FK
        date issue_date
        date due_date
        date return_date
        enum status
    }
```

- **Books** holds bibliographic details and current stock. Each ISBN is unique.
- **Members** holds contact data and eligibility. Email is unique, and deactivation preserves loan history.
- **Book transactions** holds loans. Foreign keys connect each loan to one title and member. Check constraints enforce date order, allowed stock, and consistency between return date and loan status.

The issue procedure locks the member and book rows, verifies eligibility and availability, then commits the stock decrement and loan insert together. The return procedure locks the book and current loan rows before changing their state. Both roll back and propagate database errors. Historical loans prevent deletion of their book. The final rollback validation forces an inventory constraint failure after the return procedure changes the loan status, then checks that the database restores the original loan status and return date.

Reporting uses joins for active and overdue loans, a left join and `HAVING` for borrowing activity, aggregates for inventory and monthly totals, and a `NOT EXISTS` subquery for titles with zero loans. Indexes cover foreign keys, loan status and due date, issue date, and book category. See [reporting queries](../database/05_reporting_queries.sql) and [transaction procedures](../database/04_issue_return_transactions.sql).

## Verified results

Executed on MySQL Community Server 9.6.0 on 13 December 2026 with synthetic fixtures in an isolated database instance. [Raw MySQL output](mysql-execution.txt).

| Query | Observed output |
| --- | --- |
| Inventory | 5 titles, 10 total copies, 8 available |
| Currently issued | 2 loans |
| Overdue | Clean Code, 5 days overdue |
| Most borrowed | Clean Code, 2 loans |
| Most active borrower | Anika Demo, 3 loans |
| Monthly borrowing | October 1, November 2, December 1 |
| Never borrowed | Design Patterns, Effective Java |
| Category summary | 4 categories, including 2 Software Engineering titles |

Database creation and all nine SQL validations passed. These cover book CRUD, member registration, issue, return, unavailable stock, duplicate return, inactive member rejection, rollback, and report totals with inventory reconciliation. The [second SQL validation run](mysql-validation-rerun.txt) checks the strengthened rollback case in the real return procedure. MySQL CLI runs produced the evidence. Workbench GUI execution and screenshots were not recorded.

## Reproduce

1. Connect Workbench to a MySQL 8.4+ development instance as a user allowed to create a schema and routines.
2. Open [library_management_complete.sql](../database/library_management_complete.sql) and execute the full editor on an instance where the demo database has not been populated.
3. Review the report grids and nine PASS rows. The sample dates are relative to the server date.
4. With the MySQL CLI, connect with `mysql -u YOUR_USER -p --batch` and run `SOURCE database/library_management_complete.sql` from the project folder. Once seeded, run just `05_reporting_queries.sql` or `06_validation_tests.sql` for repeat checks against the untouched sample data.
