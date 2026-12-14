# Library Management System

A menu-driven Java application for a small library. Search or manage the catalogue, register and deactivate members, issue and return books, and view eight stock and circulation reports.

The same JAR includes **Library Desk**, a local website backed by the shared JDBC service and MySQL database.

**Stack.** Java 17+ (verified with Java 25), Maven, MySQL/InnoDB, JDBC, and JUnit. JDBC provides direct control over prepared queries and exposes the MySQL procedures used to keep loan and inventory changes atomic.

```mermaid
flowchart LR
    CLI[Console] --> S[LibraryService]
    S --> DAO[LibraryDao]
    DAO --> JDBC[JdbcLibraryDao]
    JDBC --> DB[(MySQL)]
    DB --- P[Issue and return procedures]
```

The [SQL project report](docs/SQL_PROJECT_REPORT.md) contains the ER diagram, key queries, and verification details.

## Set up and run

1. Install Java 17+ and Maven. Set `JAVA_HOME` to the JDK.
2. Open [the complete script](database/library_management_complete.sql) in MySQL Workbench and run it once on a fresh MySQL 8.4+ instance. The script uses synthetic data.
3. Configure the app using [the environment example](config.env.example). Set the three variables in your terminal before starting it. PowerShell syntax is `$env:LIBRARY_DB_USER = 'your_local_user'`. Load the password privately for your terminal session.
4. A dedicated app account needs SELECT/INSERT/UPDATE/DELETE on `library_management.*` and EXECUTE on its two circulation procedures. Connector/J may require routine metadata access for callable statements. In that case add `noAccessToProcedureBodies=true` to the JDBC URL for that account. Use a schema setup account for DDL and reporting evidence generation.
5. In the project directory, run:

```powershell
mvn package
java -jar target/library-management-1.0.0.jar
```

To launch the website with the same database settings, use:

```powershell
java -jar target/library-management-1.0.0.jar --web
```

Open [Library Desk](http://127.0.0.1:8090). The site binds to the local loopback address. You can select another port by passing it after `--web`.

Run `mvn test` for the unit tests. For JDBC integration set `LIBRARY_MYSQL_TEST=true` and point the three connection variables at a seeded scratch database. The JDBC test makes and cleans up synthetic fixtures.

## Evidence and limitations

- [MySQL execution output](docs/mysql-execution.txt) and [verification summary](docs/TEST_RESULTS.md).
- The application targets a local library operator. It has no role-based login, fines, renewals, or reservation queue.
- ISBN validation checks the identifier format. It does not calculate the check digit.
- Report dates use the database server date. An issued loan becomes overdue on the day after its due date.
- Future improvements include configurable lending rules, checkout limits, renewals, and pagination for larger catalogues.
