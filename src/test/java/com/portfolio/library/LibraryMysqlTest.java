package com.portfolio.library;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;

import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.*;

@EnabledIfEnvironmentVariable(named = "LIBRARY_MYSQL_TEST", matches = "true")
class LibraryMysqlTest {
    @Test void realCatalogueAndCirculation() throws Exception {
        Database db = Database.fromEnvironment();
        LibraryService service = new LibraryService(new JdbcLibraryDao(db));
        long book = 0;
        long member = 0;
        long secondMember = 0;
        try {
            book = service.add(book(0, "JDBC Fixture"));
            long id = book;
            service.update(book(id, "JDBC Fixture Updated"));
            assertEquals(id, service.books("Fixture Updated").get(0).id());
            assertTrue(service.books("' OR 1=1").isEmpty());
            service.delete(id);
            assertThrows(IllegalArgumentException.class, () -> service.availability(id));

            book = service.add(book(0, "JDBC Fixture"));
            long circulatingBook = book;
            member = service.register(member(0, "JDBC Fixture"));
            long memberId = member;
            service.update(member(memberId, "Updated JDBC Fixture"));
            assertTrue(service.members().stream().anyMatch(m -> m.id() == memberId && m.name().startsWith("Updated")));
            service.setStatus(memberId, Member.Status.INACTIVE);
            var inactive = assertThrows(java.sql.SQLException.class, () -> service.issue(circulatingBook, memberId, 14));
            assertEquals("45000", inactive.getSQLState());
            service.setStatus(memberId, Member.Status.ACTIVE);
            secondMember = service.register(new Member(0, "Second JDBC Fixture", "jdbc-second@example.test",
                "+12025550107", null, null));
            long secondMemberId = secondMember;

            var executor = Executors.newFixedThreadPool(2);
            long loan;
            try {
                var ready = new java.util.concurrent.CountDownLatch(2);
                Callable<Long> firstAttempt = () -> issueAfterBarrier(service, ready, circulatingBook, memberId);
                Callable<Long> secondAttempt = () -> issueAfterBarrier(service, ready, circulatingBook, secondMemberId);
                var attempts = executor.invokeAll(List.of(firstAttempt, secondAttempt), 15, TimeUnit.SECONDS);
                long first = attempts.get(0).get();
                long second = attempts.get(1).get();
                assertTrue((first > 0) ^ (second > 0), "Exactly one issue must succeed");
                loan = Math.max(first, second);
            } finally {
                executor.shutdownNow();
            }
            assertEquals(0, service.availability(book).availableCopies());
            assertThrows(IllegalArgumentException.class, () -> service.delete(circulatingBook));
            service.returnLoan(loan);
            assertEquals(1, service.availability(book).availableCopies());
            assertEquals("45000", assertThrows(java.sql.SQLException.class, () -> service.returnLoan(loan)).getSQLState());
            assertTrue(service.report(1).size() > 1);
            for (int report = 2; report <= 8; report++) assertFalse(service.report(report).get(0).isEmpty());
        } finally {
            try (var connection = db.open();
                 var loans = connection.prepareStatement("DELETE FROM book_transactions WHERE book_id=? AND member_id IN (?,?)");
                 var members = connection.prepareStatement("DELETE FROM members WHERE id IN (?,?)");
                 var books = connection.prepareStatement("DELETE FROM books WHERE id=?")) {
                loans.setLong(1, book);
                loans.setLong(2, member);
                loans.setLong(3, secondMember);
                loans.executeUpdate();
                members.setLong(1, member);
                members.setLong(2, secondMember);
                members.executeUpdate();
                books.setLong(1, book);
                books.executeUpdate();
            }
        }
    }

    private static long issueAfterBarrier(LibraryService service, java.util.concurrent.CountDownLatch ready,
                                          long book, long member) throws Exception {
        ready.countDown();
        if (!ready.await(5, TimeUnit.SECONDS)) throw new IllegalStateException("Issue attempts did not synchronize");
        try {
            return service.issue(book, member, 14);
        } catch (java.sql.SQLException rejected) {
            if (!"45000".equals(rejected.getSQLState())) throw rejected;
            return 0L;
        }
    }

    private static Book book(long id, String title) {
        return new Book(id, "9999999999998", title, "Fixture Author", "Testing", "Test Press", 1, 0);
    }

    private static Member member(long id, String name) {
        return new Member(id, name, "jdbc-fixture@example.test", "+12025550108", null, null);
    }
}
