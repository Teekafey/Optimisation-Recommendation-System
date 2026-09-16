import sqlglot
from sqlglot import exp
 
from explain_parser import SQL_DIALECT

SMALL_TABLE_THRESHOLD = 1000
FILTERED_THRESHOLD = 3.0
COLUMN_THRESHOLD = 6
ROW_THRESHOLD = 5000


def rule_missing_index(node, is_driving_table=True):
    """
    RULE_MISSING_INDEX

    Detects a possible missing index when:
    1. MySQL did not use an index.
    2. MySQL identified at least one possible index.
    3. The table contains more than the calibrated
       small-table threshold.
    """
    if not is_driving_table:
        return {
            "rule_id": "RULE_MISSING_INDEX",
            "triggered": False,
            "findings": []
        }

    if (
        node["key"] is None
        and node["possible_keys"]
        and node["table_row_count"] is not None
        and node["table_row_count"] > SMALL_TABLE_THRESHOLD
    ):
        finding = {
            "rule_id": "RULE_MISSING_INDEX",
            "issue": "Missing Index",
            "table_name": node["actual_table_name"],
            "severity": "HIGH",
            "evidence": {
                "table_row_count": node["table_row_count"],
                "small_table_threshold": SMALL_TABLE_THRESHOLD,
                "possible_keys": node["possible_keys"],
                "key_used": node["key"],
                "access_type": node["access_type"],
                "rows_examined_estimate": node[
                    "rows_examined_estimate"
                ]
            }
        }

        return {
            "rule_id": "RULE_MISSING_INDEX",
            "triggered": True,
            "findings": [finding]
        }

    return {
        "rule_id": "RULE_MISSING_INDEX",
        "triggered": False,
        "findings": []
    }

# RULE_FULL_TABLE_SCAN

def rule_full_table_scan(node):
    """
    RULE_FULL_TABLE_SCAN

    Detects a potentially wasteful full table scan when:
    1. MySQL uses a full table scan (access_type = ALL).
    2. No possible indexes are identified.
    3. The estimated percentage of rows retained after filtering
       is below the calibrated threshold of 3%.
    """

    if (
        node["access_type"] == "ALL"
        and not node["possible_keys"]
        and node["filtered"] is not None
        and node["filtered"] < FILTERED_THRESHOLD
    ):
        finding = {
            "rule_id": "RULE_FULL_TABLE_SCAN",
            "issue": "Full Table Scan",
            "table_name": node["actual_table_name"],
            "severity": "HIGH",
            "evidence": {
                "access_type": node["access_type"],
                "possible_keys": node["possible_keys"],
                "filtered": node["filtered"],
                "filtered_threshold": FILTERED_THRESHOLD,
                "rows_examined_estimate": node[
                    "rows_examined_estimate"
                ],
                "table_row_count": node["table_row_count"]
            }
        }

        return {
            "rule_id": "RULE_FULL_TABLE_SCAN",
            "triggered": True,
            "findings": [finding]
        }

    return {
        "rule_id": "RULE_FULL_TABLE_SCAN",
        "triggered": False,
        "findings": []
    }


    
#  RULE_UNNECESSARY_SUBQUERY

def rule_unnecessary_subquery(node):
    """
    RULE_UNNECESSARY_SUBQUERY

    Detects a subquery that remains nested in the execution plan
    without evidence that MySQL materialized it or optimized it away.
    """

    has_nested_query = node.get("has_unresolved_subquery", False)

    materialized = node.get("materialized_from_subquery")
    optimized_away = node.get("optimized_away_subqueries")

    if (
        has_nested_query
        and materialized is None
        and optimized_away is None
    ):
        finding = {
            "rule_id": "RULE_UNNECESSARY_SUBQUERY",
            "issue": "Unnecessary Subquery",
            "table_name": node["actual_table_name"],
            "severity": "MEDIUM",
            "evidence": {
                "nested_query_block": True,
                "materialized_from_subquery": False,
                "optimized_away_subqueries": False
            }
        }

        return {
            "rule_id": "RULE_UNNECESSARY_SUBQUERY",
            "triggered": True,
            "findings": [finding]
        }

    return {
        "rule_id": "RULE_UNNECESSARY_SUBQUERY",
        "triggered": False,
        "findings": []
    }

# RULE_UNNECESSARY_COLUMN_SELECTION
def query_uses_select_star(raw_query, dialect=SQL_DIALECT):
    try:
        parsed = sqlglot.parse_one(raw_query, dialect=dialect)
    except Exception as e:
        print(f"[query_uses_select_star] SQLGlot error: {e}")
        return False

    for select in parsed.find_all(exp.Select):
        for projection in select.expressions:
            if isinstance(projection, exp.Star):
                return True
            if isinstance(projection, exp.Column) and isinstance(projection.this, exp.Star):
                return True
    
    return False

def rule_unnecessary_column_selection(raw_query, node, column_threshold=COLUMN_THRESHOLD):
    """
    Detects SELECT * queries against tables with more than
    the configured column threshold.
    """

    findings = []

    # Check whether SELECT * is present
    if not query_uses_select_star(raw_query):
        return {
            "rule_id": "RULE_UNNECESSARY_COLUMN_SELECTION",
            "triggered": False,
            "findings": []
        }

    table_column_count = node.get("table_column_count")

    # Cannot evaluate without column count
    if table_column_count is None:
        return {
            "rule_id": "RULE_UNNECESSARY_COLUMN_SELECTION",
            "triggered": False,
            "findings": []
        }

    # Apply calibrated threshold
    if table_column_count > column_threshold:

        findings.append({
            "rule_id": "RULE_UNNECESSARY_COLUMN_SELECTION",
            "issue": "Unnecessary Column Selection",
            "table_name": node.get("actual_table_name", node.get("table_name")),
            "severity": "MEDIUM",
            "evidence": {
                "table_column_count": table_column_count,
                "column_threshold": column_threshold,
                "query_uses_select_star": True
            }
        })

    return {
        "rule_id": "RULE_UNNECESSARY_COLUMN_SELECTION",
        "triggered": len(findings) > 0,
        "findings": findings
    }

# RULE_INEFFICIENT_JOIN
FULL_SCAN_ACCESS_TYPES = {"ALL", "index"}

def rule_inefficient_join(node, is_driving_table=False):
    """
    Detects a potentially inefficient join when a non-driving
    table is accessed without an index and a large number of
    rows are estimated to be examined.
    """

    findings = []

    if is_driving_table:
        return {
            "rule_id": "RULE_INEFFICIENT_JOIN",
            "triggered": False,
            "findings": []
        }

    key = node.get("key")
    access_type = node.get("access_type")
    rows_examined = node.get("rows_examined_estimate")
    rows_produced = node.get("rows_produced_per_join")

    no_effective_seek = key is None or access_type in FULL_SCAN_ACCESS_TYPES

    if (
        no_effective_seek
        and rows_examined is not None
        and rows_examined > ROW_THRESHOLD
    ):
        findings.append({
            "rule_id": "RULE_INEFFICIENT_JOIN",
            "issue": "Inefficient Join",
            "table_name": node.get("actual_table_name"),
            "severity": "HIGH",
            "evidence": {
                "key_used": key,
                "rows_examined_estimate": rows_examined,
                "rows_produced_per_join": rows_produced,
                "row_threshold": ROW_THRESHOLD,
                "access_type": access_type
            }
        })

    return {
        "rule_id": "RULE_INEFFICIENT_JOIN",
        "triggered": len(findings) > 0,
        "findings": findings
    }

# Diagnose function for all the rules
def diagnose(raw_query, plan_nodes):
    """
    Runs all five SQL performance rules and returns
    one consolidated diagnosis.
    """

    if not plan_nodes:
        return {
            "findings": []
        }

    findings = []

    # Rules 1–4
    for index, node in enumerate(plan_nodes):
        is_driving_table = (index == 0)

        # Rule 1
        result = rule_missing_index(node, is_driving_table=is_driving_table)
        if result["triggered"]:
            findings.extend(result["findings"])

        # Rule 2
        result = rule_full_table_scan(node)
        if result["triggered"]:
            findings.extend(result["findings"])

        # Rule 3
        result = rule_unnecessary_subquery(node)
        if result["triggered"]:
            findings.extend(result["findings"])

        # Rule 4
        result = rule_unnecessary_column_selection(raw_query, node)
        if result["triggered"]:
            findings.extend(result["findings"])

        # Rule 5
        result = rule_inefficient_join(node, is_driving_table=is_driving_table)
        if result["triggered"]:
            findings.extend(result["findings"])

    # --------------------------------------------------
    # Conflict resolution:
    # Missing Index takes precedence over Full Table Scan
    # --------------------------------------------------

    final_findings = []

    for finding in findings:

        if finding["rule_id"] == "RULE_FULL_TABLE_SCAN":

            missing_index_exists = any(
                other["rule_id"] == "RULE_MISSING_INDEX"
                and other["table_name"]== finding["table_name"]
                for other in findings
            )

            if missing_index_exists:
                continue

        final_findings.append(finding)

    return {
        "findings": final_findings
    }