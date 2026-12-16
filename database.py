# Make Python - MySQL Connection
import mysql.connector


def get_connection():
    connection = mysql.connector.connect(
        host="localhost",
        port=3307,
        user="root",
        password="Forward88#",
        database="kafy_bank"
    )

    return connection


