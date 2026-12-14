package com.portfolio.library;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class ValidationTest {
    @Test void normalizesIsbnAndTrimsTitle() {
        Book book = Validation.book(new Book(0, "978-1492051961", " SQL ", " Author ", "Database", "Press", 2, 0));
        assertEquals("9781492051961", book.isbn());
        assertEquals("SQL", book.title());
    }

    @Test void rejectsNegativeStockAndMalformedIsbn() {
        assertThrows(IllegalArgumentException.class,
            () -> Validation.book(new Book(0, "9781492051961", "SQL", "Author", "Database", "Press", -1, 0)));
        assertThrows(IllegalArgumentException.class,
            () -> Validation.book(new Book(0, "invalid", "SQL", "Author", "Database", "Press", 1, 0)));
    }

    @Test void normalizesEmailAndRejectsBadContactDetails() {
        assertEquals("reader@example.test", Validation.member(
            new Member(0, "Reader", "Reader@Example.test", "+12025550106", null, null)).email());
        assertThrows(IllegalArgumentException.class,
            () -> Validation.member(new Member(0, "Reader", "reader@example", "123", null, null)));
    }
}
