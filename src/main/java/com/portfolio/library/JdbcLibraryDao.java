package com.portfolio.library;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

public final class JdbcLibraryDao implements LibraryDao {
    private final Database db;
    private final List<String> reports;

    public JdbcLibraryDao(Database db) {
        this.db = db;
        try (InputStream input = JdbcLibraryDao.class.getResourceAsStream("/05_reporting_queries.sql")) {
            if (input == null) throw new IllegalStateException("Missing packaged report queries");
            reports = List.of(new String(input.readAllBytes(), StandardCharsets.UTF_8).split(";"))
                .stream().map(String::strip).filter(sql -> sql.startsWith("SELECT")).toList();
        } catch (IOException error) {
            throw new IllegalStateException("Cannot read packaged report queries", error);
        }
    }

    @Override public long addBook(Book b) throws SQLException {
        return insert("""
            INSERT INTO books (isbn,title,author,category,publisher,total_copies,available_copies)
            VALUES (?,?,?,?,?,?,?)
            """, b.isbn(), b.title(), b.author(), b.category(), b.publisher(), b.totalCopies(), b.totalCopies());
    }

    @Override public boolean updateBook(Book b) throws SQLException {
        return change("""
            UPDATE books SET isbn=?, title=?, author=?, category=?, publisher=?,
              available_copies=? - (total_copies - available_copies), total_copies=?
            WHERE id=? AND ? >= total_copies - available_copies
            """, b.isbn(), b.title(), b.author(), b.category(), b.publisher(),
            b.totalCopies(), b.totalCopies(), b.id(), b.totalCopies());
    }

    @Override public boolean deleteBook(long id) throws SQLException {
        return change("""
            DELETE FROM books WHERE id=?
              AND NOT EXISTS (SELECT 1 FROM book_transactions WHERE book_id=?)
            """, id, id);
    }

    @Override public Optional<Book> findBook(long id) throws SQLException {
        return query("SELECT * FROM books WHERE id=?", JdbcLibraryDao::book, id).stream().findFirst();
    }

    @Override public List<Book> searchBooks(String keyword) throws SQLException {
        if (keyword.isBlank()) return query("SELECT * FROM books ORDER BY title,id", JdbcLibraryDao::book);
        String pattern = "%" + keyword.replace("!", "!!").replace("%", "!%").replace("_", "!_") + "%";
        return query("""
            SELECT * FROM books WHERE isbn LIKE ? ESCAPE '!' OR title LIKE ? ESCAPE '!'
                OR author LIKE ? ESCAPE '!' OR category LIKE ? ESCAPE '!' ORDER BY title,id
            """, JdbcLibraryDao::book, pattern, pattern, pattern, pattern);
    }

    @Override public long register(Member m) throws SQLException {
        return insert("INSERT INTO members (name,email,phone) VALUES (?,?,?)", m.name(), m.email(), m.phone());
    }

    @Override public List<Member> members() throws SQLException {
        return query("SELECT * FROM members ORDER BY name,id", row -> new Member(
            row.getLong("id"), row.getString("name"), row.getString("email"), row.getString("phone"),
            row.getDate("registration_date").toLocalDate(), Member.Status.valueOf(row.getString("status"))));
    }

    @Override public boolean updateMember(Member m) throws SQLException {
        return change("UPDATE members SET name=?, email=?, phone=? WHERE id=?", m.name(), m.email(), m.phone(), m.id());
    }

    @Override public boolean setStatus(long id, Member.Status status) throws SQLException {
        return change("UPDATE members SET status=? WHERE id=?", status.name(), id);
    }

    @Override public long issue(long book, long member, int days) throws SQLException {
        try (Connection connection = db.open();
             CallableStatement statement = connection.prepareCall("{call issue_book(?,?,?,?)}")) {
            bind(statement, book, member, days);
            statement.registerOutParameter(4, Types.BIGINT);
            statement.execute();
            return statement.getLong(4);
        }
    }

    @Override public void returnLoan(long loan) throws SQLException {
        try (Connection connection = db.open();
             CallableStatement statement = connection.prepareCall("{call return_book(?)}")) {
            statement.setLong(1, loan);
            statement.execute();
        }
    }

    @Override public List<List<String>> report(int index) throws SQLException {
        try (Connection connection = db.open();
             PreparedStatement statement = connection.prepareStatement(reports.get(index));
             ResultSet rows = statement.executeQuery()) {
            ResultSetMetaData meta = rows.getMetaData();
            List<List<String>> table = new ArrayList<>();
            List<String> columns = new ArrayList<>();
            for (int i = 1; i <= meta.getColumnCount(); i++) columns.add(meta.getColumnLabel(i));
            table.add(columns);
            while (rows.next()) {
                List<String> line = new ArrayList<>();
                for (int i = 1; i <= meta.getColumnCount(); i++) line.add(rows.getString(i));
                table.add(line);
            }
            return table;
        }
    }

    private static Book book(ResultSet row) throws SQLException {
        return new Book(row.getLong("id"), row.getString("isbn"), row.getString("title"),
            row.getString("author"), row.getString("category"), row.getString("publisher"),
            row.getInt("total_copies"), row.getInt("available_copies"));
    }

    private long insert(String sql, Object... parameters) throws SQLException {
        try (Connection connection = db.open();
             PreparedStatement statement = connection.prepareStatement(sql, Statement.RETURN_GENERATED_KEYS)) {
            bind(statement, parameters);
            statement.executeUpdate();
            try (ResultSet keys = statement.getGeneratedKeys()) {
                if (!keys.next()) throw new SQLException("No generated ID returned");
                return keys.getLong(1);
            }
        }
    }

    private boolean change(String sql, Object... parameters) throws SQLException {
        try (Connection connection = db.open(); PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            return statement.executeUpdate() == 1;
        }
    }

    private <T> List<T> query(String sql, RowMapper<T> mapper, Object... parameters) throws SQLException {
        try (Connection connection = db.open(); PreparedStatement statement = connection.prepareStatement(sql)) {
            bind(statement, parameters);
            try (ResultSet rows = statement.executeQuery()) {
                List<T> results = new ArrayList<>();
                while (rows.next()) results.add(mapper.map(rows));
                return results;
            }
        }
    }

    private static void bind(PreparedStatement statement, Object... parameters) throws SQLException {
        for (int i = 0; i < parameters.length; i++) statement.setObject(i + 1, parameters[i]);
    }

    @FunctionalInterface private interface RowMapper<T> {
        T map(ResultSet row) throws SQLException;
    }
}
