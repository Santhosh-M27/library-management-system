-- 01_schema.sql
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

-- 02_sample_data.sql
USE library_management;
-- Fresh schema example. The availability values include the two active loans below.
START TRANSACTION;
INSERT INTO books (id,isbn,title,author,category,publisher,total_copies,available_copies) VALUES
(1,'9780132350884','Clean Code','Robert C. Martin','Software Engineering','Prentice Hall',3,2),
(2,'9780262046305','Introduction to Algorithms','Thomas H. Cormen et al.','Computer Science','MIT Press',2,1),
(3,'9781492051961','Learning SQL','Alan Beaulieu','Databases','O''Reilly Media',2,2),
(4,'9780134685991','Effective Java','Joshua Bloch','Programming','Addison-Wesley',2,2),
(5,'9780201633610','Design Patterns','Erich Gamma et al.','Software Engineering','Addison-Wesley',1,1);

INSERT INTO members (id,name,email,phone,registration_date,status) VALUES
(1,'Anika Demo','anika@example.test','+12025550101',CURRENT_DATE - INTERVAL 120 DAY,'ACTIVE'),
(2,'Rohan Demo','rohan@example.test','+12025550102',CURRENT_DATE - INTERVAL 110 DAY,'ACTIVE'),
(3,'Meera Demo','meera@example.test','+12025550103',CURRENT_DATE - INTERVAL 100 DAY,'INACTIVE');

INSERT INTO book_transactions (id,book_id,member_id,issue_date,due_date,return_date,status) VALUES
(1,1,1,CURRENT_DATE - INTERVAL 58 DAY,CURRENT_DATE - INTERVAL 44 DAY,CURRENT_DATE - INTERVAL 49 DAY,'RETURNED'),
(2,1,2,CURRENT_DATE - INTERVAL 19 DAY,CURRENT_DATE - INTERVAL 5 DAY,NULL,'ISSUED'),
(3,2,1,CURRENT_DATE - INTERVAL 3 DAY,CURRENT_DATE + INTERVAL 11 DAY,NULL,'ISSUED'),
(4,3,1,CURRENT_DATE - INTERVAL 35 DAY,CURRENT_DATE - INTERVAL 21 DAY,CURRENT_DATE - INTERVAL 25 DAY,'RETURNED');
COMMIT;

-- 03_crud_operations.sql
USE library_management;
START TRANSACTION;
INSERT INTO books (isbn,title,author,category,publisher,total_copies,available_copies)
VALUES ('9780131103627','The C Programming Language','Brian W. Kernighan and Dennis M. Ritchie','Programming','Prentice Hall',2,2);
SET @demo_book_id = LAST_INSERT_ID();
SELECT id,title,total_copies,available_copies FROM books WHERE id = @demo_book_id;
UPDATE books SET total_copies = 3, available_copies = available_copies + 1 WHERE id = @demo_book_id;
SELECT id,title,total_copies,available_copies FROM books WHERE id = @demo_book_id;
DELETE FROM books WHERE id = @demo_book_id
AND NOT EXISTS (SELECT 1 FROM book_transactions WHERE book_id = @demo_book_id);
SELECT COUNT(*) AS rows_after_delete FROM books WHERE id = @demo_book_id;

INSERT INTO members (name,email,phone) VALUES ('CRUD Demo','crud@example.test','+12025550104');
SET @demo_member_id = LAST_INSERT_ID();
UPDATE members SET phone = '+12025550105', status = 'INACTIVE' WHERE id = @demo_member_id;
SELECT id,name,phone,status FROM members WHERE id = @demo_member_id;
ROLLBACK;

SET @search = '%sql%';
SELECT id,isbn,title,author,category,available_copies FROM books
WHERE title LIKE @search OR author LIKE @search OR isbn LIKE @search OR category LIKE @search
ORDER BY title,id;

-- 04_issue_return_transactions.sql
USE library_management;
DELIMITER $$

CREATE PROCEDURE IF NOT EXISTS issue_book(IN p_book BIGINT, IN p_member BIGINT, IN p_days INT, OUT p_loan BIGINT)
BEGIN
    DECLARE member_status VARCHAR(8);
    DECLARE copies INT;
    DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET p_loan = NULL;
    START TRANSACTION;
    IF p_days IS NULL OR p_days < 1 OR p_days > 90 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loan duration must be 1 to 90 days';
    END IF;
    SELECT status INTO member_status FROM members WHERE id = p_member FOR UPDATE;
    IF member_status IS NULL OR member_status <> 'ACTIVE' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'An active member is required';
    END IF;
    SELECT available_copies INTO copies FROM books WHERE id = p_book FOR UPDATE;
    IF copies IS NULL OR copies < 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book is unavailable';
    END IF;

    UPDATE books SET available_copies = available_copies - 1 WHERE id = p_book;
    INSERT INTO book_transactions (book_id,member_id,issue_date,due_date)
    VALUES (p_book,p_member,CURRENT_DATE,CURRENT_DATE + INTERVAL p_days DAY);
    SET p_loan = LAST_INSERT_ID();
    COMMIT;
END$$

CREATE PROCEDURE IF NOT EXISTS return_book(IN p_loan BIGINT)
BEGIN
    DECLARE loan_book BIGINT;
    DECLARE book_copies INT;
    DECLARE loan_status VARCHAR(8);
    DECLARE CONTINUE HANDLER FOR NOT FOUND BEGIN END;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
    SELECT book_id INTO loan_book FROM book_transactions WHERE id = p_loan;
    IF loan_book IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loan was not found';
    END IF;
    SELECT available_copies INTO book_copies FROM books WHERE id = loan_book FOR UPDATE;
    SELECT status INTO loan_status FROM book_transactions WHERE id = p_loan FOR UPDATE;
    IF loan_status IS NULL OR loan_status <> 'ISSUED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Loan is already returned';
    END IF;

    UPDATE book_transactions SET status = 'RETURNED', return_date = CURRENT_DATE WHERE id = p_loan;
    UPDATE books SET available_copies = available_copies + 1 WHERE id = loan_book;
    COMMIT;
END$$

DELIMITER ;

-- 05_reporting_queries.sql
USE library_management;

SELECT COUNT(*) AS book_titles, COALESCE(SUM(total_copies),0) AS copies,
       COALESCE(SUM(available_copies),0) AS available FROM books;

SELECT t.id,t.status,b.title,m.name,t.issue_date,t.due_date
FROM book_transactions t JOIN books b ON b.id = t.book_id
JOIN members m ON m.id = t.member_id
WHERE t.status = 'ISSUED' ORDER BY t.due_date,t.id;

SELECT t.id,b.title,m.name,t.due_date,DATEDIFF(CURRENT_DATE,t.due_date) AS days_overdue
FROM book_transactions t JOIN books b ON b.id = t.book_id
JOIN members m ON m.id = t.member_id
WHERE t.status = 'ISSUED' AND t.due_date < CURRENT_DATE ORDER BY t.due_date,t.id;

SELECT b.title,COUNT(*) AS times_borrowed FROM books b
INNER JOIN book_transactions t ON t.book_id = b.id
GROUP BY b.id,b.title ORDER BY times_borrowed DESC,b.title LIMIT 10;

SELECT m.name,COUNT(t.id) AS loans FROM members m
LEFT JOIN book_transactions t ON t.member_id = m.id
GROUP BY m.id,m.name HAVING COUNT(t.id) > 0 ORDER BY loans DESC,m.name LIMIT 10;

SELECT DATE_FORMAT(issue_date,'%Y-%m') AS month,COUNT(*) AS loans
FROM book_transactions GROUP BY DATE_FORMAT(issue_date,'%Y-%m') ORDER BY month;

SELECT b.id,b.title FROM books b
WHERE NOT EXISTS (SELECT 1 FROM book_transactions t WHERE t.book_id = b.id)
ORDER BY b.title,b.id;

SELECT category,COUNT(*) AS titles,SUM(total_copies) AS copies
FROM books GROUP BY category ORDER BY category;

-- 06_validation_tests.sql
USE library_management;
-- Run on the fresh demo database. Test fixtures use reserved demo labels.
DELIMITER $$

CREATE PROCEDURE IF NOT EXISTS run_library_checks()
BEGIN
    DECLARE test_book BIGINT;
    DECLARE test_member BIGINT;
    DECLARE test_loan BIGINT;
    DECLARE rejected BOOLEAN DEFAULT FALSE;
    DECLARE forced_failure BOOLEAN DEFAULT FALSE;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        DELETE FROM book_transactions WHERE book_id = test_book;
        DELETE FROM members WHERE id = test_member;
        DELETE FROM books WHERE id = test_book;
        RESIGNAL;
    END;

    INSERT INTO books (isbn,title,author,category,publisher,total_copies,available_copies)
    VALUES ('9999999999999','Validation Fixture','Test Author','Testing','Test Press',1,1);
    SET test_book = LAST_INSERT_ID();
    UPDATE books SET title = 'Validation Fixture Updated' WHERE id = test_book;
    IF NOT EXISTS (SELECT 1 FROM books WHERE id = test_book AND title = 'Validation Fixture Updated') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book create/read/update failed';
    END IF;
    DELETE FROM books WHERE id = test_book;
    IF ROW_COUNT() <> 1 THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Book delete failed'; END IF;
    INSERT INTO books (isbn,title,author,category,publisher,total_copies,available_copies)
    VALUES ('9999999999999','Validation Fixture','Test Author','Testing','Test Press',1,1);
    SET test_book = LAST_INSERT_ID();
    SELECT 'Book CRUD' AS test,'PASS' AS result;

    INSERT INTO members (name,email,phone) VALUES ('Validation Fixture','validation@example.test','+12025550109');
    SET test_member = LAST_INSERT_ID();
    IF NOT EXISTS (SELECT 1 FROM members WHERE id = test_member AND status = 'ACTIVE') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Member registration failed';
    END IF;
    SELECT 'Member registration' AS test,'PASS' AS result;

    CALL issue_book(test_book,test_member,14,test_loan);
    IF NOT EXISTS (SELECT 1 FROM book_transactions WHERE id = test_loan AND status = 'ISSUED'
        AND issue_date = CURRENT_DATE AND due_date = CURRENT_DATE + INTERVAL 14 DAY)
        OR (SELECT available_copies FROM books WHERE id = test_book) <> 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Issue failed';
    END IF;
    SELECT 'Issue and inventory decrement' AS test,'PASS' AS result;

    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET rejected = TRUE;
        CALL issue_book(test_book,test_member,14,@unused);
    END;
    IF NOT rejected OR (SELECT COUNT(*) FROM book_transactions WHERE book_id = test_book) <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Unavailable book check failed';
    END IF;
    SELECT 'Unavailable book rejection' AS test,'PASS' AS result;

    CALL return_book(test_loan);
    IF NOT EXISTS (SELECT 1 FROM book_transactions WHERE id = test_loan AND status = 'RETURNED'
        AND return_date = CURRENT_DATE) OR (SELECT available_copies FROM books WHERE id = test_book) <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Return failed';
    END IF;
    SELECT 'Return and inventory increment' AS test,'PASS' AS result;

    SET rejected = FALSE;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET rejected = TRUE;
        CALL return_book(test_loan);
    END;
    IF NOT rejected OR (SELECT available_copies FROM books WHERE id = test_book) <> 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Duplicate return check failed';
    END IF;
    SELECT 'Duplicate return rejection' AS test,'PASS' AS result;

    UPDATE members SET status = 'INACTIVE' WHERE id = test_member;
    SET rejected = FALSE;
    BEGIN
        DECLARE CONTINUE HANDLER FOR SQLSTATE '45000' SET rejected = TRUE;
        CALL issue_book(test_book,test_member,14,@unused);
    END;
    IF NOT rejected THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Inactive member check failed'; END IF;
    SELECT 'Inactive member rejection' AS test,'PASS' AS result;

    -- Force a check-constraint failure on the return procedure's second write.
    -- The loan update must roll back when inventory would exceed total copies.
    UPDATE members SET status = 'ACTIVE' WHERE id = test_member;
    CALL issue_book(test_book,test_member,14,test_loan);
    UPDATE books SET available_copies = 1 WHERE id = test_book;
    BEGIN
        DECLARE CONTINUE HANDLER FOR 3819 SET forced_failure = TRUE;
        CALL return_book(test_loan);
    END;
    IF NOT forced_failure OR (SELECT available_copies FROM books WHERE id = test_book) <> 1
        OR NOT EXISTS (SELECT 1 FROM book_transactions WHERE id = test_loan
            AND status = 'ISSUED' AND return_date IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Rollback check failed';
    END IF;
    SELECT 'Return procedure rollback after inventory constraint failure' AS test,'PASS' AS result;
    UPDATE books SET available_copies = 0 WHERE id = test_book;
    CALL return_book(test_loan);

    DELETE FROM book_transactions WHERE book_id = test_book;
    DELETE FROM members WHERE id = test_member;
    DELETE FROM books WHERE id = test_book;

    IF (SELECT COUNT(*) FROM books) <> 5 OR (SELECT SUM(available_copies) FROM books) <> 8
        OR (SELECT COUNT(*) FROM book_transactions WHERE status = 'ISSUED') <> 2
        OR (SELECT COUNT(*) FROM book_transactions WHERE status = 'ISSUED' AND due_date < CURRENT_DATE) <> 1
        OR (SELECT COUNT(*) FROM books b WHERE NOT EXISTS
            (SELECT 1 FROM book_transactions t WHERE t.book_id = b.id)) <> 2
        OR EXISTS (SELECT 1 FROM books b WHERE b.total_copies - b.available_copies <>
            (SELECT COUNT(*) FROM book_transactions t WHERE t.book_id = b.id AND t.status = 'ISSUED')) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Seed report figures or inventory invariant failed';
    END IF;
    SELECT 'Seed report totals and inventory reconciliation' AS test,'PASS' AS result;
END$$

DELIMITER ;

CALL run_library_checks();
DROP PROCEDURE run_library_checks;
