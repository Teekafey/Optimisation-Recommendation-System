USE kafy_bank;
/*
------ UT01 -------
-- MISSING_INDEX --
-------------------
*/
EXPLAIN ANALYZE
SELECT customer_id, first_name, last_name
FROM customers
WHERE customer_id IN (
    SELECT customer_id
    FROM accounts
    WHERE balance > 100000
);

/*
------ UT02 -------
-- MISSING_INDEX --
--- (Exception) ---
-------------------
*/
CREATE TABLE test_small_index (
    id INT PRIMARY KEY,
    value INT,
    INDEX idx_test_value (value)
);

INSERT INTO test_small_index (id, value)
SELECT n, n * 10
FROM (
    SELECT 1 n UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL
    SELECT 4 UNION ALL SELECT 5 UNION ALL SELECT 6 UNION ALL
    SELECT 7 UNION ALL SELECT 8 UNION ALL SELECT 9 UNION ALL
    SELECT 10
) numbers;

SELECT id, value
FROM test_small_index
WHERE value > 5;

-- Drop the table 
DROP TABLE test_small_index;

/*
------ UT03 -------
-- MISSING_INDEX --
--- (Boundary) ----
-------------------
*/
CREATE TABLE test_boundary_index (
    id INT PRIMARY KEY,
    value INT,
    INDEX idx_boundary_value (value)
);

INSERT INTO test_boundary_index (id, value)
WITH RECURSIVE numbers AS (
    SELECT 1 AS n

    UNION ALL

    SELECT n + 1
    FROM numbers
    WHERE n < 1000
)
SELECT n, n * 10
FROM numbers;

SELECT COUNT(*)
FROM test_boundary_index;

SELECT id, value
FROM test_boundary_index
WHERE value = 1;

-- Drop the table 
DROP TABLE test_boundary_index;

/*
-------- UT04 -------
-- FULL_TABLE_SCAN --
---------------------
*/
EXPLAIN ANALYZE
SELECT *
FROM transactions
WHERE transaction_date = '2024-05-01'
  AND amount = 999999.99;
  
/*
------- UT05 --------
-- FULL_TABLE_SCAN --
---- (Exception) ----
---------------------
*/
SELECT *
FROM transactions
WHERE amount = 999999.99;

/*
------- UT06 --------
-- FULL_TABLE_SCAN --
---- (Boundary) -----
---------------------
*/
SELECT *
FROM transactions
WHERE transaction_date = '2024-05-01'
  AND amount < 10000;
  
/*
-------- UT07 --------
-- INEFFICIENT_JOIN --
----------------------
*/ 
EXPLAIN ANALYZE
SELECT c.customer_id, a.account_id
FROM customers c
JOIN accounts a
    ON a.balance > 10000;
    
EXPLAIN ANALYZE
SELECT COUNT(*)
FROM transactions t1
CROSS JOIN transactions t2;
    
/*
-------- UT08 --------
-- INEFFICIENT_JOIN --
---- (Exception) -----
----------------------
*/ 
SELECT 
    c.first_name,
    c.last_name,
    a.account_id,
    a.balance
FROM customers c
JOIN accounts a
    ON c.customer_id = a.customer_id
WHERE c.customer_id = 1000;

/*
-------- UT09 --------
-- INEFFICIENT_JOIN --
---- (Boundary) ------
----------------------
*/ 
/*
boundary_node = {
    "table_name": "transactions",
    "actual_table_name": "transactions",
    "access_type": "ALL",
    "possible_keys": [],
    "key": None,
    "rows_examined_estimate": 5000,
    "table_row_count": 5980032
}

result = rule_inefficient_join(
    boundary_node,
    is_driving_table=False
)

print(result)
*/

/*
---------- UT10 ----------
-- UNNECESSARY_SUBQUERY --
------ (Detection) -------
--------------------------
*/ 
EXPLAIN ANALYZE
SELECT *
FROM transactions
WHERE account_id = (
    SELECT 0.7 * AVG(amount)
    FROM transactions
);

-- Fires multiple rules as well
EXPLAIN ANALYZE
SELECT *
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM accounts a
    WHERE a.customer_id = c.customer_id
      AND a.balance > 100000
);

/*
---------- UT11 ----------
-- UNNECESSARY_SUBQUERY --
------ (Exception) -------
--------------------------
*/ 
EXPLAIN ANALYZE
SELECT first_name
FROM customers
WHERE customer_id IN (
    SELECT customer_id
    FROM customers
);

/*
---------- UT12 ----------
-- UNNECESSARY_COLUMNS ---
------ (Detection) -------
--------------------------
*/ 
SELECT *
FROM transactions
limit 20;

/*
---------- UT12 ----------
-- UNNECESSARY_COLUMNS ---
------ (Exception) -------
--------------------------
*/ 
SELECT *
FROM branches;


/*
---------- SS01 ----------
----- DDL STATEMENT ------
------- (Rejected) -------
--------------------------
*/ 
CREATE TABLE test_security (
    id INT
);

/*
----------- SS02 -------------
-- Non-SELECT DML STATEMENT --
-------- (Rejected) ----------
------------------------------
*/ 
INSERT INTO customers VALUES (...);

UPDATE customers
SET first_name = 'Test'
WHERE customer_id = 1;

DELETE FROM customers
WHERE customer_id = 1;

/*
--------- SS03 ---------
-- Multiple STATEMENT --
------ (Rejected) ------
------------------------
*/ 
SELECT 1;
DROP TABLE test_security;

/*
--------- SS04 ---------
------- COMMENTS -------
------- (Parsed) ------
------------------------
*/
SELECT *
FROM customers
-- DROP TABLE branches;
WHERE customer_id = 1;

/* DROP TABLE branches; */
SELECT *
FROM customers
WHERE customer_id = 1;

/*
--------- SS05 ---------
------- INJECTION ------
---- (NOT EXECUTED) ----
------------------------
*/
SELECT *
FROM customers
WHERE first_name = '' OR '1'='1';

SELECT *
FROM customers
WHERE first_name = Treasure;

/*
--------- SS06 ---------
- ---- LONG QUERY ------
---- (NOT EXECUTED) ----
------------------------
*/SET SESSION MAX_EXECUTION_TIME = 5000;


