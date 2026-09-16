-- Create the database
CREATE DATABASE kafy_bank;
USE kafy_bank;

-- Confirm DB exists
SHOW DATABASES;

-- Create branches table
CREATE TABLE branches (
    branch_id INT AUTO_INCREMENT PRIMARY KEY,
    branch_name VARCHAR(100) NOT NULL,
    address VARCHAR(255) NOT NULL,
    city VARCHAR(100) NOT NULL,
    phone_number VARCHAR(20) NOT NULL
);

-- Create customers tables
CREATE TABLE customers (
    customer_id INT AUTO_INCREMENT PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    date_of_birth DATE NOT NULL,
    email VARCHAR(150) NOT NULL,
    registration_date DATE NOT NULL,
    branch_id INT NOT NULL,

    CONSTRAINT fk_customers_branch
        FOREIGN KEY (branch_id)
        REFERENCES branches(branch_id),

    INDEX idx_customers_branch_id (branch_id)
);

-- Add Unique constraint for emails
ALTER TABLE customers
ADD CONSTRAINT uq_customers_email UNIQUE (email);

-- Create accounts table
CREATE TABLE accounts (
    account_id INT AUTO_INCREMENT PRIMARY KEY,
    branch_id INT NOT NULL,
    customer_id INT NOT NULL,
    account_type VARCHAR(20) NOT NULL,
    balance DECIMAL(15,2) NOT NULL,
    date_opened DATE NOT NULL,

    CONSTRAINT fk_accounts_branch
        FOREIGN KEY (branch_id)
        REFERENCES branches(branch_id),

    CONSTRAINT fk_accounts_customer
        FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id),

    INDEX idx_accounts_branch_id (branch_id),
    INDEX idx_accounts_customer_id (customer_id)
);

-- Create cards table
CREATE TABLE cards (
    card_id INT AUTO_INCREMENT PRIMARY KEY,
    account_id INT NOT NULL,
    card_number VARCHAR(20) NOT NULL,
    card_type VARCHAR(20) NOT NULL,
    expiry_date DATE NOT NULL,
    status VARCHAR(20) NOT NULL,

    CONSTRAINT fk_cards_account
        FOREIGN KEY (account_id)
        REFERENCES accounts(account_id),

    CONSTRAINT uq_cards_card_number UNIQUE (card_number),

    INDEX idx_cards_account_id (account_id)
);

-- Create loans table
CREATE TABLE loans (
    loan_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    loan_amount DECIMAL(15,2) NOT NULL,
    interest_rate DECIMAL(5,2) NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    status VARCHAR(20) NOT NULL,

    CONSTRAINT fk_loans_customer
        FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id),

    INDEX idx_loans_customer_id (customer_id)
);

-- Create transaction table
CREATE TABLE transactions (
    transaction_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    account_id INT NOT NULL,
    transaction_type VARCHAR(20) NOT NULL,
    amount DECIMAL(15,2) NOT NULL,
    transaction_date DATETIME NOT NULL,

    CONSTRAINT fk_transactions_account
        FOREIGN KEY (account_id)
        REFERENCES accounts(account_id)
        
	-- Deliberately no index on transaction_date
);

-- Confirm indexes on transactions
SHOW INDEX FROM transactions;

-- Confirm tables in database
SHOW TABLES;

-- Populate the tables
-- The Branches table
INSERT INTO branches (
    branch_name,
    address,
    city,
    phone_number
)
VALUES
('Victoria Island Branch', '12 Adeola Odeku Street', 'Lagos', '08010000001'),
('Ikeja Branch', '25 Allen Avenue', 'Lagos', '08010000002'),
('Yaba Branch', '18 Herbert Macaulay Way', 'Lagos', '08010000003'),
('Surulere Branch', '45 Adeniran Ogunsanya Street', 'Lagos', '08010000004'),
('Lekki Branch', '8 Admiralty Way', 'Lagos', '08010000005'),

('Wuse Branch', '15 Aminu Kano Crescent', 'Abuja', '08010000006'),
('Garki Branch', '22 Ahmadu Bello Way', 'Abuja', '08010000007'),
('Maitama Branch', '10 Aguiyi Ironsi Street', 'Abuja', '08010000008'),

('Port Harcourt Branch', '30 Aba Road', 'Port Harcourt', '08010000009'),
('GRA Branch', '14 Olu Obasanjo Road', 'Port Harcourt', '08010000010'),

('New Haven Branch', '20 Chime Avenue', 'Enugu', '08010000011'),
('Independence Layout Branch', '7 Ogui Road', 'Enugu', '08010000012'),

('Bodija Branch', '16 Secretariat Road', 'Ibadan', '08010000013'),
('Dugbe Branch', '35 Liberty Road', 'Ibadan', '08010000014'),

('Ado-Ekiti Branch', '11 Bank Road', 'Ado-Ekiti', '08010000015'),
('Akure Branch', '24 Oyemekun Road', 'Akure', '08010000016'),
('Abeokuta Branch', '9 Lalubu Street', 'Abeokuta', '08010000017'),
('Ilorin Branch', '42 Ibrahim Taiwo Road', 'Ilorin', '08010000018'),
('Benin City Branch', '17 Akpakpava Road', 'Benin City', '08010000019'),
('Kano Branch', '28 Murtala Mohammed Way', 'Kano', '08010000020');

-- Verify branches table has been populated
SELECT COUNT(*) AS branch_count
FROM branches;

SELECT *
FROM branches
ORDER BY branch_id;

-- Populate the customers tbale
-- Create staging table for customer_names being imported
CREATE TABLE customer_names_staging (
    first_name VARCHAR(50),
    last_name VARCHAR(50)
);

-- Verify customer_names_staging has been populated
SELECT COUNT(*) AS imported_names
FROM customer_names_staging;

SELECT *
FROM customer_names_staging
LIMIT 10;

-- Check for potential duplicates
SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT CONCAT(first_name, '|', last_name)) AS distinct_name_combinations
FROM customer_names_staging;

-- 50k rows for the customers table
INSERT INTO customers (
    first_name,
    last_name,
    date_of_birth,
    email,
    registration_date,
    branch_id
)
SELECT
    first_name,
    last_name,

    -- Random date of birth: approximately 18–78 years old
    DATE_ADD(
        '1948-01-01',
        INTERVAL FLOOR(
            RAND() * DATEDIFF('2008-01-01', '1948-01-01')
        ) DAY
    ),

    -- Unique email
    CONCAT(
        LOWER(first_name),
        '.',
        LOWER(last_name),
        rn,
        '@kafybank.com'
    ),

    -- Registration date between 2020 and 2025
    DATE_ADD(
        '2020-01-01',
        INTERVAL FLOOR(
            RAND() * DATEDIFF('2026-01-01', '2020-01-01')
        ) DAY
    ),

    -- Distribute customers across the 20 branches
    MOD(rn - 1, 20) + 1

FROM (
    SELECT
        first_name,
        last_name,
        ROW_NUMBER() OVER () AS rn
    FROM customer_names_staging
) AS numbered_names;

-- Verify customers table has been populated
SELECT *
FROM customers
LIMIT 10;

-- 100k rowns for the accounts table
INSERT INTO accounts (
    branch_id,
    customer_id,
    account_type,
    balance,
    date_opened
)
SELECT
    c.branch_id,
    c.customer_id,

    CASE
        WHEN n.account_no = 1 THEN 'SAVINGS'
        ELSE 'CURRENT'
    END AS account_type,

    ROUND(
        CASE
            WHEN n.account_no = 1 THEN 5000 + RAND() * 195000
            ELSE 10000 + RAND() * 490000
        END,
        2
    ) AS balance,

    DATE_ADD(
        c.registration_date,
        INTERVAL FLOOR(
            RAND() * GREATEST(
                1,
                DATEDIFF('2026-08-24', c.registration_date)
            )
        ) DAY
    ) AS date_opened

FROM customers c
CROSS JOIN (
    SELECT 1 AS account_no
    UNION ALL
    SELECT 2
) AS n;

-- Verify accounts table has been populated
SELECT *
FROM accounts
LIMIT 10;

-- Populate the cards table
INSERT INTO cards (
    account_id,
    card_number,
    card_type,
    expiry_date,
    status
)
SELECT
    a.account_id,

    -- Synthetic unique 16-digit card number
    CONCAT(
        '5399',
        LPAD(a.account_id, 12, '0')
    ) AS card_number,

    -- Account-based card type
    CASE
        WHEN a.account_type = 'SAVINGS' THEN 'DEBIT'
        ELSE 'CREDIT'
    END AS card_type,

    -- Expiry date between approximately 2 and 5 years from today
    DATE_ADD(
        CURDATE(),
        INTERVAL (24 + FLOOR(RAND() * 37)) MONTH
    ) AS expiry_date,

    -- Most cards active, small percentage blocked
    CASE
        WHEN RAND() < 0.90 THEN 'ACTIVE'
        WHEN RAND() < 0.95 THEN 'BLOCKED'
        ELSE 'EXPIRED'
    END AS status

FROM accounts a
ORDER BY a.account_id
LIMIT 45000;

-- Verify cards table has been populated
SELECT *
FROM cards
LIMIT 10;

-- Populate the loans table
INSERT INTO loans (
    customer_id,
    loan_amount,
    interest_rate,
    start_date,
    end_date,
    status
)
SELECT
    c.customer_id,

    -- Loan amount between 100,000 and 5,000,000
    ROUND(100000 + RAND() * 4900000, 2) AS loan_amount,

    -- Interest rate between 5% and 20%
    ROUND(5 + RAND() * 15, 2) AS interest_rate,

    -- Loan started sometime between 2021 and 2025
    @start_date := DATE_ADD(
        '2021-01-01',
        INTERVAL FLOOR(
            RAND() * DATEDIFF('2026-01-01', '2021-01-01')
        ) DAY
    ) AS start_date,

    -- Loan duration between 1 and 5 years
    DATE_ADD(
        @start_date,
        INTERVAL (1 + FLOOR(RAND() * 5)) YEAR
    ) AS end_date,

    -- Loan status distribution
    CASE
        WHEN RAND() < 0.65 THEN 'ACTIVE'
        WHEN RAND() < 0.90 THEN 'PAID'
        ELSE 'DEFAULTED'
    END AS status

FROM customers c
ORDER BY c.customer_id
LIMIT 30000;

-- Verify loans table has been populated
SELECT *
FROM loans
LIMIT 10;

/* Populate transactions tables
This will be done in batches
Batch	AccountIDs
1	    1–16,666
2	    16,667–33,333
3	    33,334–50,000
4	    50,001–66,666
5	    66,667–83,333
6	    83,334–100,000
*/

-- A helper table for generating numbers
CREATE TABLE transaction_numbers (
    n INT PRIMARY KEY
);

INSERT INTO transaction_numbers (n)
VALUES
(1),(2),(3),(4),(5),(6),(7),(8),(9),(10),
(11),(12),(13),(14),(15),(16),(17),(18),(19),(20),
(21),(22),(23),(24),(25),(26),(27),(28),(29),(30),
(31),(32),(33),(34),(35),(36),(37),(38),(39),(40),
(41),(42),(43),(44),(45),(46),(47),(48),(49),(50),
(51),(52),(53),(54),(55),(56),(57),(58),(59),(60);


INSERT INTO transactions (
    account_id,
    transaction_type,
    amount,
    transaction_date
)
SELECT
    a.account_id,

    CASE
        WHEN RAND() < 0.7 THEN 'DEBIT'
        ELSE 'CREDIT'
    END,

    ROUND(
        100 + RAND() * 499900,
        2
    ),

    DATE_ADD(
        '2023-01-01',
        INTERVAL FLOOR(
            RAND() * DATEDIFF('2026-08-25', '2023-01-01')
        ) DAY
    )

FROM accounts a
CROSS JOIN transaction_numbers n
WHERE a.account_id BETWEEN 83334 AND 100000;

-- Verify number of rows
SELECT COUNT(*) AS transaction_count
FROM transactions;

-- Verify transactions table has been populated
SELECT *
FROM transactions
LIMIT 10;




