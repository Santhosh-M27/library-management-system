package com.portfolio.library;

import java.sql.SQLException;
import java.util.NoSuchElementException;
import java.util.Scanner;

public record Console(LibraryService library, Scanner input) {
    public void run() {
        System.out.println("""
            Library Management
            1 List books        2 Search books       3 Check availability
            4 Add book          5 Update book        6 Delete book
            7 List members      8 Register member    9 Update member
            10 Set membership   11 Issue book        12 Return book
            13 Reports          0 Exit
            """);
        while (true) {
            try {
                switch (ask("Menu choice")) {
                    case "0" -> { return; }
                    case "1" -> list(library.books(""));
                    case "2" -> list(library.books(ask("Title, author, ISBN or category")));
                    case "3" -> System.out.println(library.availability(id("Book ID")));
                    case "4" -> System.out.println("Book ID " + library.add(readBook(0)));
                    case "5" -> { library.update(readBook(id("Book ID"))); System.out.println("Book updated"); }
                    case "6" -> { library.delete(id("Book ID")); System.out.println("Book deleted"); }
                    case "7" -> list(library.members());
                    case "8" -> System.out.println("Member ID " + library.register(readMember(0)));
                    case "9" -> { library.update(readMember(id("Member ID"))); System.out.println("Member updated"); }
                    case "10" -> {
                        long member = id("Member ID");
                        library.setStatus(member, Member.Status.valueOf(ask("ACTIVE or INACTIVE").toUpperCase(java.util.Locale.ROOT)));
                        System.out.println("Membership updated");
                    }
                    case "11" -> System.out.println("Loan ID " +
                        library.issue(id("Book ID"), id("Member ID"), Integer.parseInt(ask("Loan days"))));
                    case "12" -> { library.returnLoan(id("Loan ID")); System.out.println("Book returned"); }
                    case "13" -> reports();
                    default -> System.out.println("Choose a listed menu option");
                }
            } catch (SQLException error) {
                System.out.println(switch (String.valueOf(error.getSQLState())) {
                    case "45000" -> error.getMessage();
                    case "23000" -> "A unique value or linked record prevents this operation.";
                    default -> "Database operation failed (SQL state " + error.getSQLState() + ").";
                });
            } catch (IllegalArgumentException error) {
                System.out.println("Invalid input. " + error.getMessage());
            } catch (NoSuchElementException endOfInput) {
                return;
            }
        }
    }

    private void reports() throws SQLException {
        System.out.println("""
            1 Inventory            2 Issued books         3 Overdue books
            4 Most borrowed        5 Most active members  6 Monthly loans
            7 Never borrowed       8 Category counts
            """);
        var rows = library.report(Integer.parseInt(ask("Report number")));
        rows.forEach(row -> System.out.println(String.join(" | ", row)));
        if (rows.size() == 1) System.out.println("No rows found.");
    }

    private Book readBook(long id) {
        return new Book(id, ask("ISBN"), ask("Title"), ask("Author"), ask("Category"),
            ask("Publisher"), Integer.parseInt(ask("Total copies")), 0);
    }

    private Member readMember(long id) {
        return new Member(id, ask("Name"), ask("Email"), ask("Phone"), null, null);
    }

    private long id(String prompt) {
        return Long.parseLong(ask(prompt));
    }

    private String ask(String prompt) {
        System.out.print(prompt + "> ");
        return input.nextLine().strip();
    }

    private static void list(java.util.List<?> rows) {
        if (rows.isEmpty()) System.out.println("No rows found.");
        rows.forEach(System.out::println);
    }
}
