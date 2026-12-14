package com.portfolio.library;

public record Book(long id, String isbn, String title, String author, String category,
                   String publisher, int totalCopies, int availableCopies) {}
