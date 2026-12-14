package com.portfolio.library;

import java.util.Locale;

final class Validation {
    private Validation() {}

    static Book book(Book book) {
        String isbn = book.isbn().strip().replace("-", "").toUpperCase(Locale.ROOT);
        if (!isbn.matches("[0-9]{13}|[0-9]{9}[0-9X]")) {
            throw new IllegalArgumentException("Enter a 10- or 13-character ISBN");
        }
        if (book.totalCopies() < 0) throw new IllegalArgumentException("Copies cannot be negative");
        return new Book(book.id(), isbn, field(book.title(), 200, "Title"), field(book.author(), 150, "Author"),
            field(book.category(), 80, "Category"), field(book.publisher(), 150, "Publisher"), book.totalCopies(), 0);
    }

    static Member member(Member member) {
        String email = field(member.email(), 254, "Email").toLowerCase(Locale.ROOT);
        String phone = field(member.phone(), 20, "Phone");
        if (!email.matches("[^\\s@]+@[^\\s@.]+(?:\\.[^\\s@.]+)+")) {
            throw new IllegalArgumentException("Enter a valid email address");
        }
        if (!phone.matches("\\+?[0-9]{7,15}")) throw new IllegalArgumentException("Enter 7 to 15 phone digits");
        return new Member(member.id(), field(member.name(), 150, "Name"), email, phone, null, null);
    }

    static String field(String value, int max, String name) {
        String clean = value.strip();
        if (clean.isEmpty() || clean.codePointCount(0, clean.length()) > max) {
            throw new IllegalArgumentException(name + " must be 1 to " + max + " characters");
        }
        return clean;
    }

    static long id(long id) {
        if (id < 1) throw new IllegalArgumentException("IDs must be positive");
        return id;
    }
}
