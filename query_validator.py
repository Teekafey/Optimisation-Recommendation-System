import threading
 
import sqlglot
from sqlglot import exp
import sqlparse
from sqlparse.tokens import Keyword
 
from explain_parser import SQL_DIALECT

ALLOWED_ENTRY_KEYWORDS = {"SELECT", "WITH"}

DISALLOWED_STATEMENTS = {
    "INSERT",
    "UPDATE",
    "DELETE",
    "CREATE",
    "ALTER",
    "DROP",
    "TRUNCATE",
    "RENAME",
    "GRANT",
    "REVOKE"
}

DISALLOWED_KEYWORDS_ANYWHERE = DISALLOWED_STATEMENTS | {"INTO"}

def validate_query(query):
    """
    Validates user SQL before execution.

    Only a single SELECT statement is permitted.
    """

    if not query or not query.strip():
        return {
            "valid": False,
            "error": "Query cannot be empty."
        }

    # Parse the input into SQL statements
    statements = sqlparse.parse(query)

    # Reject empty input after parsing
    if not statements:
        return {
            "valid": False,
            "error": "Invalid SQL query."
        }

    # Remove statements that contain only whitespace/comments
    meaningful_statements = [
        statement
        for statement in statements
        if statement.token_first(skip_cm=True) is not None
    ]

    # Reject multiple statements
    if len(meaningful_statements) != 1:
        return {
            "valid": False,
            "error": "Multiple SQL statements are not allowed."
        }

    statement = meaningful_statements[0]

    # Determine the first meaningful SQL keyword
    first_keyword = None
    for token in statement.flatten():
        if token.ttype is not None and token.ttype in Keyword:
            first_keyword = token.value.upper()
            break 

    if first_keyword is None:
        return {
            "valid": False,
            "error": "Invalid SQL query."
        }

    # Reject anything other than SELECT
    if first_keyword not in ALLOWED_ENTRY_KEYWORDS:
        if first_keyword in DISALLOWED_STATEMENTS:
            return {
                "valid": False,
                "error": f"{first_keyword} statements are not allowed."
            }

        return {
            "valid": False,
            "error": "Only SELECT statements are allowed."
        }
    
    for token in statement.flatten():
        if token.ttype is not None and token.ttype in Keyword:
            value = token.value.upper()
 
            if value == "INTO":
                return {
                    "valid": False,
                    "error": "SELECT ... INTO is not allowed "
                             "(file or variable writes are blocked)."
                }
 
            if value in DISALLOWED_STATEMENTS:
                return {
                    "valid": False,
                    "error": f"{value} statements are not allowed."
                }

 
    return {
        "valid": True,
        "error": None
    }

MAX_RESULT_ROWS = 10_000

def enforce_result_limit(query, max_rows=MAX_RESULT_ROWS, dialect=SQL_DIALECT):
    try:
        parsed = sqlglot.parse_one(query, dialect=dialect)
    except Exception as e:
        print(f"[enforce_result_limit] SQLGlot error: {e}")
        return {"query": query, "was_modified": False, "original_limit": None}

    existing_limit_node = parsed.args.get("limit")
    original_limit = None

    if existing_limit_node is not None:
        try:
            original_limit = int(existing_limit_node.expression.this)
        except (AttributeError, TypeError,ValueError):
            original_limit = None

    needs_rewrite = existing_limit_node is None or original_limit is not None and original_limit > max_rows

    if not needs_rewrite:
        return {"query": query, "was_modified": False, "original_limit": original_limit}

    parsed.set("limit", exp.Limit(expression=exp.Literal.number(max_rows)))

    return {
        "query": parsed.sql(dialect=dialect),
        "was_modified": True,
        "original_limit": original_limit
    }

DEFAULT_QUERY_TIMEOUT_SECONDS = 10  # seconds

def execute_with_timeout(
    get_connection_fn,
    connection,
    cursor,
    sql,
    params=None,
    timeout_seconds=DEFAULT_QUERY_TIMEOUT_SECONDS
):
    """
    Executes a SQL query with a timeout.

    If the query takes longer than the specified timeout, it will be terminated.
    """

    result_container = {"result": None, "error": None}

    try:
        cursor.execute(f"SET SESSION MAX_EXECUTION_TIME = {int(timeout_seconds * 1000)}")
    except Exception as e:
        print(f"[execute_with_timeout] couldn't set MAX_EXECUTION_TIME "
              f"(MariaDB? use max_statement_time instead): {e}")
 
    result_holder = {}
 
    def run():
        try:
            cursor.execute(sql, params)
            result_holder["rows"] = cursor.fetchall()
        except Exception as e:
            result_holder["error"] = e
 
    worker = threading.Thread(target=run, daemon=True)
    worker.start()
    worker.join(timeout_seconds)

    if worker.is_alive():
        try:
            connection_id = connection.connection_id
            kill_connection = get_connection_fn()
            kill_cursor = kill_connection.cursor()
            kill_cursor.execute(f"KILL QUERY {connection_id}")
            kill_cursor.close()
            kill_connection.close()
        except Exception as kill_error:
            print(f"[execute_with_timeout] failed to KILL runaway query: {kill_error}")
 
        return None, f"Query exceeded {timeout_seconds}s timeout and was aborted (NFR5)."
 
    if "error" in result_holder:
        error_text = str(result_holder["error"])
        timeout_signatures = ("MAX_EXECUTION_TIME", "max_statement_time", "1317", "3024")
        if any(sig in error_text for sig in timeout_signatures):
            return None, f"Query exceeded {timeout_seconds}s timeout and was aborted (NFR5)."
        return None, f"Query failed: {error_text}"
 
    return result_holder.get("rows"), None