import json

from database import get_connection

from explain_parser import (extract_plan_nodes, extract_subquery_info)

from rule_engine import diagnose
from query_validator import (validate_query, execute_with_timeout)

from llm_client import (generate_recommendation, build_prompt)
from response_validator import (validate_llm_response, format_llm_response)

DATABASE_NAME = "kafy_bank"  
QUERY_TIMEOUT_SECONDS = 5


def analyze_query(query):
    connection = get_connection()

    try:

        # 1. Validate the query

        validation = validate_query(query)
        if not validation["valid"]:
            return {
                "success": False,
                "error": validation["error"]
            }

        # 2. Get EXPLAIN plan

        cursor = connection.cursor()

        rows, timeout_error = execute_with_timeout(
            get_connection,
            connection,
            cursor,
            f"EXPLAIN FORMAT=JSON {query}"
        )

        if timeout_error:
            return {
                "success": False,
                "error": "Unable to process the EXPLAIN output."
            }

        try:
            explain_output = json.loads(rows[0][0])
        except Exception:
            return {
                "success": False,
                "error": "Unable to process the EXPLAIN output."
            }
        
        #3. Extract plan information

        subquery_info = extract_subquery_info(
            explain_output
        )

        plan_nodes = extract_plan_nodes(
            explain_output,
            query,
            connection,
            cursor,
            DATABASE_NAME
        )

        # 4. Diagnose the query

        diagnosis = diagnose(
            query,
            plan_nodes
        )

        # 5. Build LLM prompt

        prompt = build_prompt(
            query,
            diagnosis
        )

        # 6. Generate LLM recommendation
        try:

            llm_response = generate_recommendation(
                prompt
            )

            # 7. Validate LLM response
            llm_validation = validate_llm_response(
                llm_response
            )

            if llm_validation["valid"]:

                formatted_response = format_llm_response(
                    llm_validation["data"]
                )

                return {
                    "success": True,
                    "query": query,
                    "diagnosis": diagnosis,
                    "recommendation": formatted_response,
                    "recommendation_available": True
                }

            else:
                return {
                    "success": True,
                    "query": query,
                    "diagnosis": diagnosis,
                    "recommendation": None,
                    "recommendation_available": False,
                    "recommendation_error": llm_validation["error"]
                }


        except Exception:

            return {
                "success": True,
                "query": query,
                "diagnosis": diagnosis,
                "recommendation": None,
                "recommendation_available": False,
                "recommendation_error": "Recommendation unavailable."
            }

    finally:

        try:
            cursor.close()
        except:
            pass

        try:
            connection.close()
        except:
            pass