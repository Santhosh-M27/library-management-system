package com.portfolio.library;

import java.sql.SQLException;
import java.util.List;

public record LibraryService(LibraryDao dao) {
    public long add(Book book) throws SQLException {
        return dao.addBook(Validation.book(book));
    }

    public void update(Book book) throws SQLException {
        Validation.id(book.id());
        if (!dao.updateBook(Validation.book(book))) {
            throw new IllegalArgumentException("Check the book ID and set total copies at or above outstanding loans");
        }
    }

    public void delete(long id) throws SQLException {
        if (!dao.deleteBook(Validation.id(id))) throw new IllegalArgumentException("Book is missing or has loan history");
    }

    public Book availability(long id) throws SQLException {
        return dao.findBook(Validation.id(id)).orElseThrow(() -> new IllegalArgumentException("Book not found"));
    }

    public List<Book> books(String query) throws SQLException {
        return dao.searchBooks(query.isBlank() ? "" : Validation.field(query, 200, "Search"));
    }

    public long register(Member member) throws SQLException {
        return dao.register(Validation.member(member));
    }

    public List<Member> members() throws SQLException {
        return dao.members();
    }

    public void update(Member member) throws SQLException {
        Validation.id(member.id());
        if (!dao.updateMember(Validation.member(member))) throw new IllegalArgumentException("Member not found");
    }

    public void setStatus(long id, Member.Status status) throws SQLException {
        if (!dao.setStatus(Validation.id(id), status)) throw new IllegalArgumentException("Member not found");
    }

    public long issue(long book, long member, int days) throws SQLException {
        if (days < 1 || days > 90) throw new IllegalArgumentException("Loan duration must be 1 to 90 days");
        return dao.issue(Validation.id(book), Validation.id(member), days);
    }

    public void returnLoan(long loan) throws SQLException {
        dao.returnLoan(Validation.id(loan));
    }

    public List<List<String>> report(int number) throws SQLException {
        if (number < 1 || number > 8) throw new IllegalArgumentException("Choose report 1 through 8");
        return dao.report(number - 1);
    }
}
