package com.portfolio.library;

import java.sql.SQLException;
import java.util.List;
import java.util.Optional;

public interface LibraryDao {
    long addBook(Book book) throws SQLException;
    boolean updateBook(Book book) throws SQLException;
    boolean deleteBook(long id) throws SQLException;
    Optional<Book> findBook(long id) throws SQLException;
    List<Book> searchBooks(String keyword) throws SQLException;
    long register(Member member) throws SQLException;
    List<Member> members() throws SQLException;
    boolean updateMember(Member member) throws SQLException;
    boolean setStatus(long id, Member.Status status) throws SQLException;
    long issue(long book, long member, int days) throws SQLException;
    void returnLoan(long loan) throws SQLException;
    List<List<String>> report(int index) throws SQLException;
}
