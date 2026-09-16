import sqlglot
from sqlglot import exp

SQL_DIALECT = "mysql"

def get_table_row_count(connection, database_name, table_name):
    cursor = connection.cursor()

    try:
        query = """
            SELECT TABLE_ROWS
            FROM information_schema.TABLES
            WHERE TABLE_SCHEMA = %s
            AND TABLE_NAME = %s
        """
        cursor.execute(query, (database_name, table_name))
        result = cursor.fetchone()
        return result[0] if result else None
    except Exception as e:
        print(f"[extract_plan_nodes] row-count lookup failed for "
              f"{database_name}.{table_name}: {e}")
        return None
    finally:
        cursor.close()
        

def get_table_column_count(cursor, database_name, table_name):
    if not table_name or table_name.startswith("<"):
        return None

    try:
        cursor.execute("""
            SELECT COUNT(*)
            FROM INFORMATION_SCHEMA.COLUMNS
            WHERE TABLE_SCHEMA = %s
            AND TABLE_NAME = %s
        """, (database_name, table_name))
        result = cursor.fetchone()
        return result[0] if result else None
    except Exception as e:
        print(f"[extract_plan_nodes] column-count lookup failed for "
              f"{database_name}.{table_name}: {e}")
        return None
    

def get_table_aliases(raw_query):
    """
    Creates a mapping between SQL aliases and physical table names.

    Example:
        FROM customers c
        JOIN accounts a

    returns:
        {
            "c": "customers",
            "a": "accounts"
        }
    """

    parsed_query = sqlglot.parse_one(raw_query, dialect=SQL_DIALECT)
 
    aliases = {}
    ambiguous = set()
 
    for table in parsed_query.find_all(exp.Table):
        physical_name = table.name
        alias = table.alias or physical_name
 
        if alias in aliases and aliases[alias] != physical_name:
            ambiguous.add(alias)
        else:
            aliases[alias] = physical_name
 
    for alias in ambiguous:
        print(f"[get_table_aliases] alias '{alias}' is reused for more "
              f"than one physical table in this query; cannot safely "
              f"resolve it, skipping row/column-count lookup for it.")
        aliases[alias] = None
 
    return aliases

def contains_nested_query_block(node):
    """
    Checks whether a node contains a nested query_block.
    """

    if not isinstance(node, dict):
        return False

    for key, value in node.items():

        if key == "query_block":
            return True

        if isinstance(value, dict):
            if contains_nested_query_block(value):
                return True

        elif isinstance(value, list):
            for item in value:
                if contains_nested_query_block(item):
                    return True

    return False

def contains_subquery_resolution_marker(node):
    """
    Recursively checks whether "materialized_from_subquery" or
    "optimized_away_subqueries" appears anywhere in node
    """

    if not isinstance(node, dict):
        return False

    for key, value in node.items():

        if key in ["materialized_from_subquery", "optimized_away_subqueries"]:
            return True

        if isinstance(value, dict):
            if contains_subquery_resolution_marker(value):
                return True

        elif isinstance(value, list):
            for item in value:
                if contains_subquery_resolution_marker(item):
                    return True

    return False

def extract_plan_nodes(
    explain_json,
    raw_query,
    connection,
    cursor,
    database_name
):
    plan_nodes = []

    table_aliases = get_table_aliases(raw_query)

    row_count_cache = {}
    column_count_cache = {}
 
    def cached_row_count(table_name):
        if table_name not in row_count_cache:
            row_count_cache[table_name] = get_table_row_count(
                connection, database_name, table_name
            )
        return row_count_cache[table_name]
 
    def cached_column_count(table_name):
        if table_name not in column_count_cache:
            column_count_cache[table_name] = get_table_column_count(
                cursor, database_name, table_name
            )
        return column_count_cache[table_name]

    def traverse(node, cursor):
        if isinstance(node, dict):

            if "table" in node:
                table = node["table"]

                plan_table_name = table.get("table_name")

                # Resolve EXPLAIN alias to actual table name
                actual_table_name = table_aliases.get(
                    plan_table_name,
                    plan_table_name
                )

                # Don't query information_schema for
                # internal/derived tables such as <subquery2>
                if (
                    actual_table_name
                    and not actual_table_name.startswith("<")
                ):
                    table_row_count = cached_row_count(actual_table_name)
                    table_column_count = cached_column_count(actual_table_name)
                else:
                    table_row_count = None
                    table_column_count = None

                sibling_context = {
                    k: v for k, v in node.items() if k != "table"
                }
                has_unresolved_subquery = (
                    contains_nested_query_block(table)
                    and not (contains_subquery_resolution_marker(table)
                    or contains_subquery_resolution_marker(sibling_context)) 
                )
                materialized_from_subquery = table.get(
                    "materialized_from_subquery"
                )
                optimized_away_subqueries = table.get(
                    "optimized_away_subqueries"
                )
 

                plan_nodes.append({
                    "table_name": plan_table_name,
                    "actual_table_name": actual_table_name,
                    "access_type": table.get("access_type"),
                    "possible_keys": table.get("possible_keys") or [],
                    "key": table.get("key"),
                    "rows_examined_estimate": table.get(
                        "rows_examined_per_scan"
                    ),
                    "rows_produced_per_join": table.get(
                        "rows_produced_per_join"
                    ),
                    "filtered": (
                        float(table["filtered"])
                        if table.get("filtered") is not None
                        else None
                    ),
                    "used_columns": table.get(
                        "used_columns", []
                    ),
                    "table_row_count": table_row_count,
                    "table_column_count": table_column_count,
                    "has_unresolved_subquery": has_unresolved_subquery,
                    "materialized_from_subquery": materialized_from_subquery,
                    "optimized_away_subqueries": optimized_away_subqueries,
                })

                # Continue searching inside this table node
                traverse(table, cursor)

            # Traverse all other values
            for key, value in node.items():
                if key != "table":
                    traverse(value, cursor)

        elif isinstance(node, list):

            for item in node:
                traverse(item, cursor)

    traverse(explain_json, cursor)

    return plan_nodes

def extract_subquery_info(explain_json):
    """
    Extracts subquery-related structures from EXPLAIN FORMAT=JSON.

    Returns a list describing where subqueries occur and whether
    MySQL materialized or optimized them away.
    """

    subqueries = []

    def traverse(node):

        if isinstance(node, dict):

            # Detect a materialized subquery
            if "materialized_from_subquery" in node:

                subqueries.append({
                    "type": "materialized",
                    "materialized_from_subquery": node[
                        "materialized_from_subquery"
                    ],
                    "optimized_away_subqueries": node.get(
                        "optimized_away_subqueries"
                    )
                })

            # Detect explicitly optimized-away subqueries
            if "optimized_away_subqueries" in node:

                subqueries.append({
                    "type": "optimized_away",
                    "materialized_from_subquery": node.get(
                        "materialized_from_subquery"
                    ),
                    "optimized_away_subqueries": node[
                        "optimized_away_subqueries"
                    ]
                })

            # Continue recursively
            for value in node.values():
                traverse(value)

        elif isinstance(node, list):

            for item in node:
                traverse(item)

    traverse(explain_json)

    return subqueries