QUERY_TIMEOUT_SECONDS = 5

# Confirm that the connection to MySQL is successful
import json

from database import get_connection

import json
 
from database import get_connection
 
import sqlglot
from sqlglot import exp
 
from explain_parser import (
    extract_plan_nodes,
    extract_subquery_info
)
from rule_engine import diagnose, SQL_DIALECT
from query_validator import validate_query, execute_with_timeout
from llm_client import (generate_recommendation, build_prompt)
from response_validator import (validate_llm_response, format_llm_response)
 
connection = get_connection()
 
if connection.is_connected():
    print("Successfully connected to MySQL!")

query = """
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
    )
LIMIT 10;
"""

validation = validate_query(query)
if not validation ["valid"]:
    print(f"Query rejected: {validation['error']}")
    connection.close()
    raise SystemExit(1)

cursor = connection.cursor()

rows, timeout_error = execute_with_timeout(
    get_connection,
    connection,
    cursor,
    f"EXPLAIN FORMAT=JSON {query}"
)
 
if timeout_error:
    print(f"Failed to EXPLAIN query: {timeout_error}")
    cursor.close()
    connection.close()
    raise SystemExit(1)
 
try:
    explain_output = json.loads(rows[0][0])
except Exception as e:
    print(f"Failed to EXPLAIN query: {e}")
    cursor.close()
    connection.close()
    raise SystemExit(1)

subquery_info = extract_subquery_info(explain_output)

print("\nSUBQUERY INFORMATION:")
print(subquery_info)


# Test the extract_plan_nodes function

plan_nodes = extract_plan_nodes(
    explain_output,
    query,
    connection,
    cursor,
    "kafy_bank"
)

for node in plan_nodes:
    print(node)


# RULES

diagnosis = diagnose(
    query,
    plan_nodes
)

print("\nFINAL DIAGNOSIS:")
print(diagnosis)

prompt = build_prompt(
    query,
    diagnosis
)

print("\nLLM PROMPT:")
print(prompt)

try:
    llm_response = generate_recommendation(prompt)

    validation = validate_llm_response(llm_response)

    if validation["valid"]:
        print("\nLLM RECOMMENDATION:")
        formatted_response = format_llm_response(validation["data"])
        print(formatted_response)

    else:
        print("\nRECOMMENDATION UNAVAILABLE:")
        print(validation["error"])

        print("\nRULE-BASED DIAGNOSIS:")
        print(diagnosis)
   
except Exception:
    print("\nRECOMMENDATION UNAVAILABLE")
    print("The LLM recommendation could not be generated.")
    print("\nRULE-BASED DIAGNOSIS:")
    print(diagnosis)

parsed = sqlglot.parse_one(query, dialect=SQL_DIALECT)

print("\nSQLGLOT PARSED:")
print(parsed)


for node in parsed.walk():
    if isinstance(node, exp.Subquery):
        print(node)

cursor.close()
connection.close()