from flask import Flask, render_template, request

from analysis_pipeline import analyze_query


app = Flask(__name__)


@app.route("/", methods=["GET", "POST"])
def index():

    result = None
    error = None

    if request.method == "POST":

        query = request.form.get("query", "").strip()

        if not query:

            error = "Please enter a SQL query."

        else:

            result = analyze_query(query)

    return render_template(
        "index.html",
        result=result,
        error=error
    )


if __name__ == "__main__":
    app.run(debug=True)