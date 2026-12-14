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
