/*
-------- Evaluation Metrics ------------
------ Before-and-after-comparison -----
*/
-- Q1
SHOW INDEXES FROM accounts;

CREATE INDEX idx_accounts_balance_customer_id ON accounts (balance, customer_id);

CREATE INDEX idx_customers_customer_id_lookup ON customers (customer_id, first_name, last_name);

ALTER TABLE accounts DROP INDEX idx_accounts_balance_customer_id;

ALTER TABLE customers DROP INDEX idx_customers_customer_id_lookup;


-- Q4
CREATE INDEX idx_transactions_date_amount ON transactions (transaction_date, amount);

ALTER TABLE transactions DROP INDEX idx_transactions_date_amount;


-- Q6
CREATE INDEX idx_accounts_customer_balance ON accounts (customer_id, balance);

EXPLAIN ANALYZE
SELECT c.customer_id, a.account_id
FROM customers c
JOIN accounts a ON c.customer_id = a.customer_id
WHERE a.balance > 10000;

ALTER TABLE accounts DROP INDEX idx_accounts_customer_balance;


-- Q7
EXPLAIN ANALYZE
SELECT COUNT(*) FROM transactions;


-- Q9
CREATE INDEX idx_transactions_account_id ON transactions(account_id);

SET @threshold = (SELECT 0.7 * AVG(amount) FROM transactions);

EXPLAIN ANALYZE
SELECT *
FROM transactions
WHERE account_id = @threshold;

ALTER TABLE transactions DROP INDEX idx_transactions_account_id; -- FK


-- Q10
CREATE INDEX idx_customers_customer_id ON customers(customer_id);
CREATE INDEX idx_accounts_balance_customer ON accounts(balance, customer_id);

EXPLAIN ANALYZE
SELECT c.customer_id, c.first_name, c.last_name, c.email
FROM customers c
WHERE EXISTS (
    SELECT 1
    FROM accounts a
    WHERE a.customer_id = c.customer_id
      AND a.balance > 100000
);


ALTER TABLE customers DROP INDEX idx_customers_customer_id;
ALTER TABLE accounts DROP INDEX idx_accounts_balance_customer;


-- Q11
CREATE INDEX idx_customers_customer_id ON customers (customer_id);

ALTER TABLE customers DROP INDEX idx_customers_customer_id;


-- Q14
CREATE INDEX idx_orders_custkey_orderdate ON orders (o_custkey, o_orderdate);
CREATE INDEX idx_customer_mktsegment_custkey ON customer (c_mktsegment, c_custkey);

ALTER TABLE orders DROP INDEX idx_orders_custkey_orderdate;
ALTER TABLE customer DROP INDEX idx_customer_mktsegment_custkey;

SHOW INDEX FROM orders;
SHOW INDEX FROM customer;

ANALYZE TABLE orders;

EXPLAIN ANALYZE
SELECT
    l_orderkey,
    SUM(l_extendedprice * (1 - l_discount)) AS revenue,
    o_orderdate,
    o_shippriority
FROM
    customer FORCE INDEX (idx_customer_mktsegment_custkey),
    orders FORCE INDEX (idx_orders_custkey_orderdate),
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
CREATE INDEX idx_orders_custkey_orderdate ON orders (o_custkey, o_orderdate);
CREATE INDEX idx_customer_mktsegment ON customer (c_mktsegment);

EXPLAIN ANALYZE
SELECT c.c_custkey, c.c_name, o.o_orderkey, o.o_orderdate, l.l_quantity, l.l_extendedprice
FROM customer c
JOIN orders o ON c.c_custkey = o.o_custkey
JOIN lineitem l ON l.l_orderkey = o.o_orderkey
WHERE c.c_mktsegment = 'HOUSEHOLD'
  AND o.o_orderdate < '1995-03-06'
  AND l.l_shipdate > '1995-03-06'
LIMIT 10;

ALTER TABLE orders DROP INDEX idx_orders_custkey_orderdate;
ALTER TABLE customer DROP INDEX idx_customer_mktsegment;


-- Q16
SELECT @@innodb_buffer_pool_size / 1024 / 1024 AS pool_size_mb;

SET GLOBAL innodb_buffer_pool_size = 2147483648;

ALTER TABLE lineitem ADD INDEX idx_lineitem_shipdate_discount_quantity (l_shipdate, l_discount, l_quantity, l_extendedprice), ALGORITHM=INPLACE, LOCK=NONE;
SET SESSION sort_buffer_size = 67108864; -- 64MB for this connection session
SHOW INDEX from lineitem;


-- Q17
ALTER TABLE lineitem ADD INDEX idx_lineitem_partkey_qty_price (l_partkey, l_quantity, l_extendedprice), ALGORITHM=INPLACE, LOCK=NONE;
CREATE INDEX idx_part_key_brand_container ON part(p_partkey, p_brand, p_container);

EXPLAIN ANALYZE
WITH avg_qty AS (
    SELECT l_partkey, AVG(l_quantity) AS avg_qty
    FROM lineitem
    GROUP BY l_partkey
)
SELECT SUM(l.l_extendedprice) / 7.0 AS avg_yearly
FROM lineitem l
JOIN part p ON p.p_partkey = l.l_partkey
JOIN avg_qty a ON a.l_partkey = p.p_partkey
WHERE p.p_brand = 'Brand#15'
  AND p.p_container = 'MED PACK'
  AND l.l_quantity < 0.2 * a.avg_qty;
  
SHOW INDEXES FROM lineitem;



