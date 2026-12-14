# Library verification

Executed 13 December 2026 on Windows with Java 25.0.1, Maven 3.9.15, and MySQL Community Server 9.6.0, using an isolated loopback database and fictional fixtures.

| Verification | Status | Evidence |
| --- | --- | --- |
| Fresh database, demo data and eight reports | PASS | [MySQL CLI output](mysql-execution.txt) |
| SQL book CRUD, member registration, issue and return | PASS | SQL validation lines in the CLI output |
| SQL unavailable stock, inactive member and duplicate return | PASS | SQL validation lines in the CLI output |
| SQL rollback in the real return procedure | PASS | [Validation rerun](mysql-validation-rerun.txt) forced a stock constraint error and confirmed the prior loan update was rolled back |
| Report totals and inventory reconciliation | PASS | SQL assertions on the demo dataset |
| Three JUnit input validation tests | PASS | Maven Surefire, 3 run, 0 failures, 0 errors |
| JDBC integration test | PASS | Maven Surefire, 1 run, 0 failures, 0 errors. Covered catalogue and member changes, two distinct members competing for the last copy, duplicate return, and all reports |
| Maven packaging and packaged console | PASS | `mvn -B package` and [console run](console-execution.txt) |
| MySQL Workbench GUI | NOT RUN | MySQL CLI executed the same complete script |
