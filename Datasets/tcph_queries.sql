USE tpch;

-- Q1
EXPLAIN ANALYZE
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

EXPLAIN ANALYZE
SELECT
    o_orderkey,
    o_custkey,
    o_orderdate,
    o_totalprice
FROM orders
WHERE o_orderdate = '1995-03-06';


-- Q3
EXPLAIN analyze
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

-- Altered query to construct an unnecessary-column-selection test case
SELECT
    *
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

-- Q6
EXPLAIN ANALYZE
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
EXPLAIN ANALYZE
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


-- Missing Index
-- Q1 index drop test
CREATE TABLE missing_index_test LIKE orders;

-- Load threshold_test table
INSERT INTO missing_index_test SELECT * FROM orders;

CREATE INDEX idx_orders_orderdate
ON missing_index_test(o_orderdate);

SELECT
    o_orderkey,
    o_custkey,
    o_totalprice,
    o_orderdate
FROM orders
WHERE o_orderdate > '1995-03-06';

DROP TABLE missing_index_test;