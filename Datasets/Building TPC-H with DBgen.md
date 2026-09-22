\# Building TPC-H with DBgen



\## 1. Install WSL



Run in PowerShell (as Administrator):

```powershell

wsl --install

```



\## 2. Install build tools inside Ubuntu (WSL)



```bash

sudo apt update \&\& sudo apt upgrade -y

sudo apt install build-essential git -y

``` git -y



\## 3. Get the dbgen source



```bash

git clone https://github.com/electrum/tpch-dbgen.git

cd tpch-dbgen

```



\## 4. Configure the Makefile



```bash

cp makefile.suite makefile

nano makefile

```



Replace the contents with:



```makefile

CC      = gcc

DATABASE= ORACLE

MACHINE = LINUX

WORKLOAD= TPCH



CFLAGS = -O -std=gnu89 -DDBNAME=\\"dss\\" -DLINUX -DORACLE -DTPCH -DRNG\_TEST -D\_FILE\_OFFSET\_BITS=64

```



\## 5. Build it



```bash

make

./dbgen -h

```



\## 6. Generate data at scale factor 2



```bash

./dbgen -s 2

```



\## 7. Confirm \& Clean



```bash

ls -lh \*.tbl



\#  Strip trailing delimiters from .tbl files

for f in \*.tbl; do sed -i 's/|$//' "$f"; done

```



\## 8. In MySQL - Find secure upload folder



```sql

SHOW VARIABLES LIKE 'secure\_file\_priv';

```

> Note the path returned (e.g., `C:\\ProgramData\\MySQL\\MySQL Server 8.0\\Uploads\\`).



\## 9. In WSL - Copy files into the secure directory



```bash

cp \*.tbl "/mnt/c/ProgramData/MySQL/MySQL Server 8.0/Uploads/"

```



\## 10. Load the data into MySQL



```sql

CREATE DATABASE IF NOT EXISTS tpch;

USE tpch;



CREATE TABLE IF NOT EXISTS region (

&#x20;   r\_regionkey  INTEGER NOT NULL PRIMARY KEY,

&#x20;   r\_name       CHAR(25) NOT NULL,

&#x20;   r\_comment    VARCHAR(152)

);



CREATE TABLE IF NOT EXISTS nation (

&#x20;   n\_nationkey  INTEGER NOT NULL PRIMARY KEY,

&#x20;   n\_name       CHAR(25) NOT NULL,

&#x20;   n\_regionkey  INTEGER NOT NULL,

&#x20;   n\_comment    VARCHAR(152)

);



CREATE TABLE IF NOT EXISTS part (

&#x20;   p\_partkey     INTEGER NOT NULL PRIMARY KEY,

&#x20;   p\_name        VARCHAR(55) NOT NULL,

&#x20;   p\_mfgr        CHAR(25) NOT NULL,

&#x20;   p\_brand       CHAR(10) NOT NULL,

&#x20;   p\_type        VARCHAR(25) NOT NULL,

&#x20;   p\_size        INTEGER NOT NULL,

&#x20;   p\_container   CHAR(10) NOT NULL,

&#x20;   p\_retailprice DECIMAL(15,2) NOT NULL,

&#x20;   p\_comment     VARCHAR(23) NOT NULL

);



CREATE TABLE IF NOT EXISTS supplier (

&#x20;   s\_suppkey     INTEGER NOT NULL PRIMARY KEY,

&#x20;   s\_name        CHAR(25) NOT NULL,

&#x20;   s\_address     VARCHAR(40) NOT NULL,

&#x20;   s\_nationkey   INTEGER NOT NULL,

&#x20;   s\_phone       CHAR(15) NOT NULL,

&#x20;   s\_acctbal     DECIMAL(15,2) NOT NULL,

&#x20;   s\_comment     VARCHAR(101) NOT NULL

);



CREATE TABLE IF NOT EXISTS partsupp (

&#x20;   ps\_partkey     INTEGER NOT NULL,

&#x20;   ps\_suppkey     INTEGER NOT NULL,

&#x20;   ps\_availqty    INTEGER NOT NULL,

&#x20;   ps\_supplycost  DECIMAL(15,2) NOT NULL,

&#x20;   ps\_comment     VARCHAR(199) NOT NULL,

&#x20;   PRIMARY KEY (ps\_partkey, ps\_suppkey)

);



CREATE TABLE IF NOT EXISTS customer (

&#x20;   c\_custkey     INTEGER NOT NULL PRIMARY KEY,

&#x20;   c\_name        VARCHAR(25) NOT NULL,

&#x20;   c\_address     VARCHAR(40) NOT NULL,

&#x20;   c\_nationkey   INTEGER NOT NULL,

&#x20;   c\_phone       CHAR(15) NOT NULL,

&#x20;   c\_acctbal     DECIMAL(15,2) NOT NULL,

&#x20;   c\_mktsegment  CHAR(10) NOT NULL,

&#x20;   c\_comment     VARCHAR(117) NOT NULL

);



CREATE TABLE IF NOT EXISTS orders (

&#x20;   o\_orderkey       BIGINT NOT NULL PRIMARY KEY,

&#x20;   o\_custkey        INTEGER NOT NULL,

&#x20;   o\_orderstatus    CHAR(1) NOT NULL,

&#x20;   o\_totalprice     DECIMAL(15,2) NOT NULL,

&#x20;   o\_orderdate      DATE NOT NULL,

&#x20;   o\_orderpriority  CHAR(15) NOT NULL,

&#x20;   o\_clerk          CHAR(15) NOT NULL,

&#x20;   o\_shippriority   INTEGER NOT NULL,

&#x20;   o\_comment        VARCHAR(79) NOT NULL

);



CREATE TABLE IF NOT EXISTS lineitem (

&#x20;   l\_orderkey       BIGINT NOT NULL,

&#x20;   l\_partkey        INTEGER NOT NULL,

&#x20;   l\_suppkey        INTEGER NOT NULL,

&#x20;   l\_linenumber     INTEGER NOT NULL,

&#x20;   l\_quantity       DECIMAL(15,2) NOT NULL,

&#x20;   l\_extendedprice  DECIMAL(15,2) NOT NULL,

&#x20;   l\_discount       DECIMAL(15,2) NOT NULL,

&#x20;   l\_tax            DECIMAL(15,2) NOT NULL,

&#x20;   l\_returnflag     CHAR(1) NOT NULL,

&#x20;   l\_linestatus     CHAR(1) NOT NULL,

&#x20;   l\_shipdate       DATE NOT NULL,

&#x20;   l\_commitdate     DATE NOT NULL,

&#x20;   l\_receiptdate    DATE NOT NULL,

&#x20;   l\_shipinstruct   CHAR(25) NOT NULL,

&#x20;   l\_shipmode       CHAR(10) NOT NULL,

&#x20;   l\_comment        VARCHAR(44) NOT NULL,

&#x20;   PRIMARY KEY (l\_orderkey, l\_linenumber)

);

```



In WSL, load data:



```bash

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/region.tbl'

INTO TABLE region FIELDS TERMINATED BY '|' LINES TERMINATED BY '\\n';



LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/nation.tbl'

INTO TABLE nation FIELDS TERMINATED BY '|' LINES TERMINATED BY '\\n';



LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/supplier.tbl'

INTO TABLE supplier FIELDS TERMINATED BY '|' LINES TERMINATED BY '\\n';



LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/customer.tbl'

INTO TABLE customer FIELDS TERMINATED BY '|' LINES TERMINATED BY '\\n';



LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/part.tbl'

INTO TABLE part FIELDS TERMINATED BY '|' LINES TERMINATED BY '\\n';



LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/partsupp.tbl'

INTO TABLE partsupp FIELDS TERMINATED BY '|' LINES TERMINATED BY '\\n';



LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/orders.tbl'

INTO TABLE orders FIELDS TERMINATED BY '|' LINES TERMINATED BY '\\n';



LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/lineitem.tbl'

INTO TABLE lineitem FIELDS TERMINATED BY '|' LINES TERMINATED BY '\\n';

```



\## 11. Confirm queries folder exists



Inside `tpch-dbgen` directory, confirm that the queries folder exists and contains template files:



```bash

ls queries/

```



\## 12. Set the DSS\_QUERY environment variable



```bash

export DSS\_QUERY=queries

```



\## 13. Generate the SQL files



```bash

./qgen -s 1 1 > q1.sql

./qgen -s 1 3 > q3.sql

./qgen -s 1 6 > q6.sql

./qgen -s 1 17 > q17.sql

```



Inspect:

```bash

cat q1.sql

```



\## 14. Locate the queries



Path:

```

\\\\wsl$\\Ubuntu\\home\\teekafy\\tpch-dbgen

```

