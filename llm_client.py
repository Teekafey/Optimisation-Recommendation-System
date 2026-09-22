import os
import time
import json
from urllib import response

from dotenv import load_dotenv
load_dotenv()
from groq import Groq


MODEL = "openai/gpt-oss-120b"
TEMPERATURE = 0.2
MAX_TOKENS = 1000 
TIMEOUT_SECONDS = 10
MAX_RETRIES = 1


client = Groq(
    api_key=os.environ.get("GROQ_API_KEY"),
    timeout=TIMEOUT_SECONDS
)


def generate_recommendation(prompt):
    """
    Sends the prompt to the Groq LLM.

    Retries once if the request fails.
    Raises an exception if both attempts fail.
    """

    for attempt in range(MAX_RETRIES + 1):

        try:
            response = client.chat.completions.create(
                model=MODEL,
                messages=[
                    {
                        "role": "user",
                        "content": prompt
                    }
                ],
                temperature=TEMPERATURE,
                max_tokens=MAX_TOKENS,
                reasoning_effort="low"
            )

            print("GROQ RESPONSE OBJECT:")
            print(response)

            return response.choices[0].message.content

        except Exception as e:

            if attempt == MAX_RETRIES:
                raise e

            time.sleep(1)

# PROMPT BUILDING FUNCTION

def build_prompt(raw_query, diagnosis):
    """
    Builds a constrained prompt for the LLM.

    The rule engine remains the authoritative source of diagnosis.
    The LLM is responsible for explaining the findings and
    generating grounded optimization recommendations.
    """

    diagnosis_json = json.dumps(
        diagnosis,
        indent=2
    )

    prompt = f"""
You are a SQL query performance optimization assistant.

Your task is to explain and recommend improvements ONLY for
the performance issues identified by the rule engine.

The rule engine is authoritative.
Do NOT invent additional performance problems.
Do NOT contradict the rule engine.
Do NOT execute the SQL.
Do NOT modify database data.

DATABASE DIALECT:
MySQL

ORIGINAL QUERY:
{raw_query}

RULE ENGINE DIAGNOSIS:
{diagnosis_json}

For each finding:

1. Explain the identified performance issue clearly.
2. Explain why the evidence indicates this issue.
3. Provide a specific optimization recommendation.
4. Provide an example of an improved SQL query or index statement
   where appropriate. 
5. Do not recommend changes unrelated to the identified findings.

Return ONLY valid JSON using this structure:

{{
    "summary": "Brief overall explanation",
    "recommendations": [
        {{
            "rule_id": "RULE_ID",
            "issue": "Issue identified by the rule engine",
            "explanation": "Why this is a performance problem",
            "recommendation": "Specific recommended action",
            "example": "Example SQL statement where appropriate"
        }}
    ]
}}
"""

    return prompt