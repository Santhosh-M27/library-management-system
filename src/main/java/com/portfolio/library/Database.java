package com.portfolio.library;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

public record Database(String url, String user, String password) {
    public static Database fromEnvironment() {
        return new Database(
            System.getenv().getOrDefault("LIBRARY_DB_URL", "jdbc:mysql://127.0.0.1:3306/library_management"),
            required("LIBRARY_DB_USER"), required("LIBRARY_DB_PASSWORD"));
    }

    private static String required(String key) {
        String value = System.getenv(key);
        if (value == null || value.isBlank()) throw new IllegalArgumentException("Set " + key);
        return value;
    }

    public Connection open() throws SQLException {
        return DriverManager.getConnection(url, user, password);
    }
}
