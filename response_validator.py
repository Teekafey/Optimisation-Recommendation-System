import json


def validate_llm_response(response):
    """
    Validates the structure and content of the LLM response.

    Returns:
        dict: Validation result
    """

    # Check that a response was actually returned
    if not response or not response.strip():
        return {
            "valid": False,
            "error": "LLM returned an empty response."
        }

    # Convert the response from JSON text to Python object
    try:
        data = json.loads(response)

    except json.JSONDecodeError:
        return {
            "valid": False,
            "error": "LLM response is not valid JSON."
        }

    # The response must be a JSON object
    if not isinstance(data, dict):
        return {
            "valid": False,
            "error": "LLM response must be a JSON object."
        }

    # Check required top-level fields
    if "summary" not in data:
        return {
            "valid": False,
            "error": "LLM response is missing the 'summary' field."
        }

    if "recommendations" not in data:
        return {
            "valid": False,
            "error": "LLM response is missing the 'recommendations' field."
        }

    # Recommendations must be a list
    if not isinstance(data["recommendations"], list):
        return {
            "valid": False,
            "error": "'recommendations' must be a list."
        }

    # Validate each recommendation
    required_fields = {
        "rule_id",
        "issue",
        "explanation",
        "recommendation",
        "example"
    }

    for recommendation in data["recommendations"]:

        if not isinstance(recommendation, dict):
            return {
                "valid": False,
                "error": "Each recommendation must be a JSON object."
            }

        missing_fields = required_fields - recommendation.keys()

        if missing_fields:
            return {
                "valid": False,
                "error": (
                    "Recommendation is missing required fields: "
                    + ", ".join(missing_fields)
                )
            }

    return {
        "valid": True,
        "data": data
    }

# RESPONSE FORMATTER
def format_llm_response(data):
    output = []

    output.append("\nSQL QUERY PERFORMANCE ANALYSIS")
    output.append("=" * 40)

    output.append("\nSUMMARY")
    output.append("-" * 40)
    output.append(data["summary"])

    output.append("\nRECOMMENDATIONS")
    output.append("-" * 40)

    for i, recommendation in enumerate(data["recommendations"], start=1):

        output.append(f"\n{i}. {recommendation['issue']}")
        output.append(f"   Rule: {recommendation['rule_id']}")

        output.append("\n   Why this is a problem:")
        output.append(f"   {recommendation['explanation']}")

        output.append("\n   Recommendation:")
        output.append(f"   {recommendation['recommendation']}")

        output.append("\n   Example:")
        output.append(f"   {recommendation['example']}")

    return "\n".join(output)
