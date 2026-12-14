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
