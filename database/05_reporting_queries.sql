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
