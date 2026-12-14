CREATE DATABASE IF NOT EXISTS library_management CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE library_management;

CREATE TABLE IF NOT EXISTS books (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    isbn VARCHAR(13) NOT NULL UNIQUE,
    title VARCHAR(200) NOT NULL,
    author VARCHAR(150) NOT NULL,
    category VARCHAR(80) NOT NULL,
    publisher VARCHAR(150) NOT NULL,
    total_copies INT NOT NULL,
    available_copies INT NOT NULL,
    CONSTRAINT book_isbn CHECK (isbn REGEXP '^[0-9]{13}$|^[0-9]{9}[0-9X]$'),
    CONSTRAINT book_text CHECK (CHAR_LENGTH(TRIM(title)) > 0 AND CHAR_LENGTH(TRIM(author)) > 0
        AND CHAR_LENGTH(TRIM(category)) > 0 AND CHAR_LENGTH(TRIM(publisher)) > 0),
    CONSTRAINT book_inventory CHECK (total_copies >= 0 AND available_copies BETWEEN 0 AND total_copies),
    INDEX books_category (category)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS members (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    email VARCHAR(254) NOT NULL UNIQUE,
    phone VARCHAR(20) NOT NULL,
    registration_date DATE NOT NULL DEFAULT (CURRENT_DATE),
    status ENUM('ACTIVE','INACTIVE') NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT member_text CHECK (CHAR_LENGTH(TRIM(name)) > 0 AND email LIKE '%_@_%._%'),
    CONSTRAINT member_phone CHECK (phone REGEXP '^[+]?[0-9]{7,15}$')
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS book_transactions (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    book_id BIGINT NOT NULL,
    member_id BIGINT NOT NULL,
    issue_date DATE NOT NULL,
    due_date DATE NOT NULL,
    return_date DATE,
    status ENUM('ISSUED','RETURNED') NOT NULL DEFAULT 'ISSUED',
    FOREIGN KEY (book_id) REFERENCES books(id) ON DELETE RESTRICT,
    FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE RESTRICT,
    CONSTRAINT transaction_dates CHECK (due_date >= issue_date AND (return_date IS NULL OR return_date >= issue_date)),
    CONSTRAINT transaction_status CHECK ((status = 'ISSUED' AND return_date IS NULL)
        OR (status = 'RETURNED' AND return_date IS NOT NULL)),
    INDEX transaction_book (book_id),
    INDEX transaction_member (member_id),
    INDEX transaction_status_due (status, due_date),
    INDEX transaction_issued (issue_date)
) ENGINE=InnoDB;
