-- queries.sql -- Q1-Q5 in SQL. Same text runs on SQLite, PostgreSQL and Spark SQL.
-- Each block starts with a "-- Qn:" header; spark_exercises.py splits on those headers.

-- Q1: Which department is located in Boston?
SELECT deptno, dname
FROM dept
WHERE loc = 'BOSTON';

-- Q2: Employees who work in RESEARCH.
SELECT e.empno, e.ename
FROM emp e
JOIN dept d ON d.deptno = e.deptno
WHERE d.dname = 'RESEARCH'
ORDER BY e.empno;

-- Q3: Employees who are a manager or the president.
SELECT ename
FROM emp
WHERE job IN ('MANAGER', 'PRESIDENT')
ORDER BY ename;

-- Q4: Employees who earn more than their direct supervisor.
SELECT e.ename, e.sal, m.ename AS mgr_name, m.sal AS mgr_sal
FROM emp e
JOIN emp m ON m.empno = e.mgr
WHERE e.sal > m.sal
ORDER BY e.ename;

-- Q5: Everyone managed directly or indirectly by JONES (recursive closure).
-- UNION ALL: Spark rejects UNION inside a recursive CTE; safe because the org chart is a tree.
WITH RECURSIVE under_jones (empno, lvl) AS (
    SELECT e.empno, 1
    FROM emp e
    JOIN emp j ON j.empno = e.mgr
    WHERE j.ename = 'JONES'
    UNION ALL
    SELECT e.empno, u.lvl + 1
    FROM emp e
    JOIN under_jones u ON e.mgr = u.empno
)
SELECT u.lvl, e.ename
FROM under_jones u
JOIN emp e ON e.empno = u.empno
ORDER BY u.lvl, e.ename;
