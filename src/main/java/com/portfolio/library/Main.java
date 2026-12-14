package com.portfolio.library;

import java.io.IOException;
import java.sql.SQLException;
import java.util.Scanner;

public final class Main {
    private Main() {}

    public static void main(String[] args) {
        try {
            Database database = Database.fromEnvironment();
            try (var connection = database.open()) {
                if (!connection.isValid(5)) throw new SQLException("Database connection could not be validated");
            }
            LibraryService library = new LibraryService(new JdbcLibraryDao(database));
            if (args.length == 0) {
                try (Scanner scanner = new Scanner(System.in)) {
                    new Console(library, scanner).run();
                }
            } else if (args.length <= 2 && args[0].equals("--web")) {
                int port = Integer.parseInt(args.length == 2 ? args[1] : System.getenv().getOrDefault("PORT", "8090"));
                new LibraryWeb(library).start(port);
            } else {
                throw new IllegalArgumentException("Usage: java -jar library-management-1.0.0.jar [--web [port]]");
            }
        } catch (IOException error) {
            System.err.println("Cannot start the library website. " + error.getMessage());
            System.exit(1);
        } catch (IllegalArgumentException error) {
            System.err.println(error.getMessage());
            System.exit(1);
        } catch (SQLException error) {
            System.err.println("Cannot connect to MySQL (SQL state " + error.getSQLState() + "). Check local configuration and schema.");
            System.exit(1);
        }
    }
}
