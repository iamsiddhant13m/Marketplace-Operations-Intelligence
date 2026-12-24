"""Small helper: connect to the analytics database and run a SELECT into a DataFrame.
Password comes from the MYSQL_PWD environment variable (or a hidden prompt).
"""
import getpass
import os

import pandas as pd
import pymysql


def get_conn(host=None, port=None, user="root", database="marketplace_analytics"):
    host = host or os.environ.get("MYSQL_HOST", "localhost")
    port = int(port or os.environ.get("MYSQL_PORT", 3306))
    pwd = os.environ.get("MYSQL_PWD") or getpass.getpass(f"MySQL password for {user}: ")
    return pymysql.connect(host=host, port=port, user=user, password=pwd, database=database,
                           read_timeout=3600, autocommit=True)


def read_sql(conn, sql: str) -> pd.DataFrame:
    with conn.cursor() as cur:
        cur.execute(sql)
        cols = [d[0] for d in cur.description]
        rows = cur.fetchall()
    return pd.DataFrame(rows, columns=cols)
