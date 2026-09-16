/*
------------------------------------
-------- Threshold findings --------
------------------------------------
*/

/*
------------------------------
--- Small table threshold ----
------------------------------
*/
-- Create a disposable test table, same structure as transactions table
CREATE TABLE threshold_test LIKE transactions;

-- Load a controlled number of rows 
INSERT INTO threshold_test SELECT * FROM transactions LIMIT 1000;

-- Make sure no index exists yet, so this is a true scan
ALTER TABLE threshold_test DROP INDEX idx_account;

-- Time the scan
EXPLAIN ANALYZE SELECT * FROM threshold_test WHERE account_id = 84;

-- Add the index and time the same query
ALTER TABLE threshold_test ADD INDEX idx_account (account_id);
EXPLAIN ANALYZE SELECT * FROM threshold_test WHERE account_id = 84;

-- Truncate to repeat test
TRUNCATE threshold_test; 

-- This is repeated for the table with number of rows 10, 100, 1000, 5000, 10000, 100000, 1000000
-- Drop Table
DROP TABLE threshold_test;



/*
------------------------------
---- Filtered threshold ------
------------------------------
*/
-- Create a disposable test table, same structure as transactions
CREATE TABLE threshold_test LIKE transactions;

-- Load threshold_test table
INSERT INTO threshold_test SELECT * FROM transactions;

-- Add an index so you can compare both strategies
ALTER TABLE threshold_test ADD INDEX idx_amount_test (amount);

-- Force the index, time it, at a few different selectivity levels
EXPLAIN ANALYZE SELECT * FROM threshold_test FORCE INDEX (idx_amount_test) WHERE amount > 475000;  -- ~5% match
EXPLAIN ANALYZE SELECT * FROM threshold_test FORCE INDEX (idx_amount_test) WHERE amount > 375000;  -- ~25% match
EXPLAIN ANALYZE SELECT * FROM threshold_test FORCE INDEX (idx_amount_test) WHERE amount > 250000;  -- ~50% match
EXPLAIN ANALYZE SELECT * FROM threshold_test FORCE INDEX (idx_amount_test) WHERE amount > 125000;  -- ~75% match

-- Now force a scan instead, same four filters
EXPLAIN ANALYZE SELECT * FROM threshold_test IGNORE INDEX (idx_amount_test) WHERE amount > 475000;
EXPLAIN ANALYZE SELECT * FROM threshold_test IGNORE INDEX (idx_amount_test) WHERE amount > 375000;
EXPLAIN ANALYZE SELECT * FROM threshold_test IGNORE INDEX (idx_amount_test) WHERE amount > 250000;
EXPLAIN ANALYZE SELECT * FROM threshold_test IGNORE INDEX (idx_amount_test) WHERE amount > 125000;

-- Drop Table
DROP TABLE threshold_test;



/*
------------------------------
----- Column threshold -------
------------------------------
*/
-- Find out number of columns in each table
SELECT TABLE_NAME, COUNT(*) AS column_count
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'kafy_bank'
GROUP BY TABLE_NAME;



/*
------------------------------
------- Row threshold --------
------------------------------
*/
-- Small test copies
CREATE TABLE jointest_transactions LIKE transactions;
INSERT INTO jointest_transactions SELECT * FROM transactions LIMIT 50000;

CREATE TABLE jointest_accounts LIKE accounts;
INSERT INTO jointest_accounts SELECT * FROM accounts LIMIT 10000;  

-- Force the join to run unindexed
ALTER TABLE jointest_transactions DROP INDEX idx_account;

EXPLAIN ANALYZE
SELECT a.account_id, t.transaction_id
FROM jointest_accounts a
JOIN jointest_transactions t ON a.account_id = t.account_id;


-- Restore the index and re-run the same query
ALTER TABLE jointest_transactions ADD INDEX idx_account (account_id);

EXPLAIN ANALYZE
SELECT a.account_id, t.transaction_id
FROM jointest_accounts a
JOIN jointest_transactions t ON a.account_id = t.account_id;


-- Drop test tables
DROP TABLE jointest_accounts;
DROP TABLE jointest_transactions;