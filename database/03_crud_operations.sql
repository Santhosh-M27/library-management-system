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
