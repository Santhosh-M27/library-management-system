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
