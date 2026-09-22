/*
-------- Labelled Query ---------
----------- Corpus --------------
*/
-- Q1
-- Missing Index, Inefficient join
SELECT customer_id, first_name, last_name
FROM customers
WHERE customer_id IN (
    SELECT customer_id
    FROM accounts
    WHERE balance > 100000
);

-- Q2
-- No Issue
SELECT id, value
FROM test_small_index
WHERE value > 5;

-- Q3
-- No Issue
SELECT id, value
FROM test_boundary_index
WHERE value = 1;

-- Q4 
-- Full table scan
SELECT *
FROM transactions
WHERE transaction_date = '2024-05-01'
  AND amount = 999999.99;
  
-- Q5   
-- No Issue
SELECT *
FROM transactions
WHERE transaction_date = '2024-05-01'
  AND amount < 10000;
  
-- Q6
-- Inefficient join
SELECT c.customer_id, a.account_id
FROM customers c
JOIN accounts a
    ON a.balance > 10000;
    
-- Q7
-- Inefficient join
SELECT COUNT(*)
FROM transactions t1
CROSS JOIN transactions t2;

-- Q8
-- No Issue
SELECT 
    c.first_name,
    c.last_name,
    a.account_id,
    a.balance
FROM customers c
JOIN accounts a
    ON c.customer_id = a.customer_id
WHERE c.customer_id = 1000;

-- Q9
-- Unnecessary Subquery
SELECT *
FROM transactions
WHERE account_id = (
    SELECT 0.7 * AVG(amount)
    FROM transactions
);

-- Q10
-- Missing Index, Inefficient join, Unnecessary column selection
SELECT *
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM accounts a
    WHERE a.customer_id = c.customer_id
      AND a.balance > 100000
);

-- Q11
-- Missing Index
SELECT first_name
FROM customers
WHERE customer_id IN (
    SELECT customer_id
    FROM customers
);

-- Q12
-- No Issue
SELECT
    l_returnflag,
    l_linestatus,
    SUM(l_quantity) AS sum_qty,
    SUM(l_extendedprice) AS sum_base_price,
    SUM(l_extendedprice * (1 - l_discount)) AS sum_disc_price,
    SUM(l_extendedprice * (1 - l_discount) * (1 + l_tax)) AS sum_charge,
    AVG(l_quantity) AS avg_qty,
    AVG(l_extendedprice) AS avg_price,
    AVG(l_discount) AS avg_disc,
    COUNT(*) AS count_order
FROM
    lineitem
WHERE
    l_shipdate <= DATE '1998-12-01' - INTERVAL 97 DAY
GROUP BY
    l_returnflag,
    l_linestatus
ORDER BY
    l_returnflag,
    l_linestatus;
    
-- Q13
-- No Issue
SELECT
    o_orderkey,
    o_custkey,
    o_orderdate,
    o_totalprice
FROM orders
WHERE o_orderdate = '1995-03-06';

-- Q14
-- Inefficient join
SELECT
    l_orderkey,
    SUM(l_extendedprice * (1 - l_discount)) AS revenue,
    o_orderdate,
    o_shippriority
FROM
    customer,
    orders,
    lineitem
WHERE
    c_mktsegment = 'HOUSEHOLD'
    AND c_custkey = o_custkey
    AND l_orderkey = o_orderkey
    AND o_orderdate < '1995-03-06'
    AND l_shipdate > '1995-03-06'
GROUP BY
    l_orderkey,
    o_orderdate,
    o_shippriority
ORDER BY
    revenue DESC,
    o_orderdate
LIMIT 10;

-- Q15
-- Unnecessary column selection
SELECT *
FROM
    customer,
    orders,
    lineitem
WHERE
    c_mktsegment = 'HOUSEHOLD'
    AND c_custkey = o_custkey
    AND l_orderkey = o_orderkey
    AND o_orderdate < '1995-03-06'
    AND l_shipdate > '1995-03-06'
LIMIT 10;

-- Q16
-- Full table scan
SELECT
    SUM(l_extendedprice * l_discount) AS revenue
FROM
    lineitem
WHERE
    l_shipdate >= '1994-01-01'
    AND l_shipdate < '1994-01-01' + INTERVAL 1 YEAR
    AND l_discount BETWEEN 0.05 - 0.01 AND 0.05 + 0.01
    AND l_quantity < 25;
    
-- Q17
-- Unnecessary subquery, Inefficient join
SELECT
    SUM(l_extendedprice) / 7.0 AS avg_yearly
FROM
    lineitem,
    part
WHERE
    p_partkey = l_partkey
    AND p_brand = 'Brand#15'
    AND p_container = 'MED PACK'
    AND l_quantity < (
        SELECT
            0.2 * AVG(l_quantity)
        FROM
            lineitem
        WHERE
            l_partkey = p_partkey
    );