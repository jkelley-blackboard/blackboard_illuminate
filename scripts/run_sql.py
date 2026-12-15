#!/usr/bin/env python3
"""
Run .sql files from this repo against your Illuminate Snowflake account
for local testing. Credentials are read from a gitignored `.env` file
(never committed); see .env.example for the required fields and
docs/Illuminate_Snowflake_Connection_Info.md for where to find them.
See scripts/README.md for all options.

Usage:
    python scripts/run_sql.py SQL/unique_instructors_by_term.sql
    python scripts/run_sql.py SQL/unique_instructors_by_term.sql --limit 20
    python scripts/run_sql.py SQL/instructor_discussion_submissions.sql --param course_number=BIO-210 --param start_date=2026-01-01 --param end_date=2026-05-31
    python scripts/run_sql.py SQL/student_engagement_by_term.sql --csv local/engagement.csv
    python scripts/run_sql.py --check SQL
"""

import argparse
import csv
import io
import os
import re
import sys
from pathlib import Path

from dotenv import load_dotenv


REQUIRED_VARS = [
    "SNOWFLAKE_ACCOUNT",
    "SNOWFLAKE_USER",
    "SNOWFLAKE_PASSWORD",
    "SNOWFLAKE_WAREHOUSE",
    "SNOWFLAKE_DATABASE",
]

# {name} placeholders: a letter or underscore, then letters, digits or underscores.
# Doesn't match JSON or object literals such as '{}' or {'key': 1}.
PLACEHOLDER = re.compile(r"\{([A-Za-z_][A-Za-z0-9_]*)\}")

QUERY_KEYWORDS = ("SELECT", "WITH")


def load_config():
    load_dotenv()
    missing = [v for v in REQUIRED_VARS if not os.environ.get(v)]
    if missing:
        sys.exit(
            "Missing required environment variable(s): "
            + ", ".join(missing)
            + "\nCopy .env.example to .env and fill in your values."
        )
    return {
        "account": os.environ["SNOWFLAKE_ACCOUNT"],
        "user": os.environ["SNOWFLAKE_USER"],
        "password": os.environ["SNOWFLAKE_PASSWORD"],
        "warehouse": os.environ["SNOWFLAKE_WAREHOUSE"],
        "database": os.environ["SNOWFLAKE_DATABASE"],
        "role": os.environ.get("SNOWFLAKE_ROLE") or None,
    }


def parse_params(pairs):
    """Turn ['name=value', ...] into a dict; exit on a malformed pair."""
    params = {}
    for pair in pairs or []:
        name, sep, value = pair.partition("=")
        if not sep or not PLACEHOLDER.fullmatch("{" + name + "}"):
            sys.exit(f"--param must look like NAME=VALUE, got: {pair}")
        params[name] = value
    return params


def fill_placeholders(sql_text, params):
    """Replace {name} with its value. Returns (text, sorted list of unfilled names)."""
    filled = PLACEHOLDER.sub(lambda m: params.get(m.group(1), m.group(0)), sql_text)
    unfilled = sorted(set(PLACEHOLDER.findall(filled)))
    return filled, unfilled


def collect_sql_files(paths):
    """Expand folders to the .sql files inside them (recursively), in sorted order."""
    files = []
    for path in paths:
        if path.is_dir():
            files.extend(sorted(path.rglob("*.sql")))
        elif path.exists():
            files.append(path)
        else:
            sys.exit(f"SQL file or folder not found: {path}")
    return files


def split_sql(sql_text):
    """Split a file into statements, with comments and trailing semicolons removed."""
    from snowflake.connector.util_text import split_statements

    statements = []
    for statement, _ in split_statements(io.StringIO(sql_text), remove_comments=True):
        statement = statement.strip().rstrip(";").strip()
        if statement:
            statements.append(statement)
    return statements


def print_results(cursor, limit):
    columns = [col[0] for col in cursor.description]
    rows = cursor.fetchmany(limit)

    widths = [len(c) for c in columns]
    str_rows = [[("" if v is None else str(v)) for v in row] for row in rows]
    for row in str_rows:
        for i, val in enumerate(row):
            widths[i] = max(widths[i], len(val))

    def fmt_row(vals):
        return " | ".join(v.ljust(widths[i]) for i, v in enumerate(vals))

    print(fmt_row(columns))
    print("-+-".join("-" * w for w in widths))
    for row in str_rows:
        print(fmt_row(row))

    total = len(rows)
    more = cursor.fetchone() is not None
    print(f"\n({total} row{'s' if total != 1 else ''} shown"
          + (", more available)" if more else ")"))


def write_csv(cursor, csv_path):
    csv_path.parent.mkdir(parents=True, exist_ok=True)
    count = 0
    # utf-8-sig adds a byte order mark so Excel reads accented names correctly.
    with csv_path.open("w", newline="", encoding="utf-8-sig") as f:
        writer = csv.writer(f)
        writer.writerow([col[0] for col in cursor.description])
        for row in cursor:
            writer.writerow(["" if v is None else v for v in row])
            count += 1
    print(f"Wrote {count} row{'s' if count != 1 else ''} to {csv_path}")


def run_one(conn, sql_text, limit, csv_path):
    cursors = conn.execute_string(sql_text)
    cursor = cursors[-1]
    if not cursor.description:
        print(f"Statement executed. Rows affected: {cursor.rowcount}")
    elif csv_path:
        write_csv(cursor, csv_path)
    else:
        print_results(cursor, limit)


def check_one(conn, sql_text):
    """Compile every statement with EXPLAIN. Returns (status, detail)."""
    statements = split_sql(sql_text)
    if not statements:
        return "SKIP", "no statements"
    for statement in statements:
        keyword = statement.split(None, 1)[0].upper()
        if keyword not in QUERY_KEYWORDS:
            return "SKIP", f"not a query ({keyword})"
    cursor = conn.cursor()
    try:
        for statement in statements:
            try:
                cursor.execute("EXPLAIN " + statement)
            except Exception as exc:  # report the error and move on to the next file
                # Snowflake puts the useful detail after "SQL compilation error:",
                # on the next line, so join the lines and keep the start.
                message = " ".join(str(exc).split()) or type(exc).__name__
                return "FAIL", message[:200]
    finally:
        cursor.close()
    if len(statements) > 1:
        return "OK", f"{len(statements)} statements"
    return "OK", ""


def run_checks(conn, files, params):
    counts = {"OK": 0, "SKIP": 0, "FAIL": 0}
    width = max(len(str(f)) for f in files)
    for path in files:
        sql_text, unfilled = fill_placeholders(path.read_text(encoding="utf-8"), params)
        if unfilled:
            status, detail = "SKIP", "needs --param " + ", ".join(unfilled)
        else:
            status, detail = check_one(conn, sql_text)
        counts[status] += 1
        line = f"{str(path).ljust(width)}  {status}"
        if detail:
            line += f" ({detail})" if status == "OK" else f": {detail}"
        print(line)
    print(f"\n{len(files)} file{'s' if len(files) != 1 else ''}: "
          f"{counts['OK']} OK, {counts['SKIP']} skipped, {counts['FAIL']} failed")
    return counts["FAIL"] == 0


def main():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("sql_files", type=Path, nargs="+",
                        help="A .sql file to run; with --check, any number of files and folders")
    parser.add_argument("--limit", type=int, default=50,
                        help="Max rows to display (default: 50)")
    parser.add_argument("--param", action="append", metavar="NAME=VALUE",
                        help="Replace {NAME} in the SQL with VALUE; repeat for each placeholder")
    parser.add_argument("--csv", type=Path, metavar="PATH",
                        help="Write all result rows to a CSV file instead of printing them")
    parser.add_argument("--check", action="store_true",
                        help="Compile each statement with EXPLAIN instead of running it")
    args = parser.parse_args()

    if args.check and args.csv:
        sys.exit("--csv can't be combined with --check.")
    if not args.check and (len(args.sql_files) != 1 or args.sql_files[0].is_dir()):
        sys.exit("Give exactly one .sql file to run (use --check for several, or a folder).")

    params = parse_params(args.param)
    files = collect_sql_files(args.sql_files)
    if not files:
        sys.exit("No .sql files found.")

    if not args.check:
        sql_text, unfilled = fill_placeholders(files[0].read_text(encoding="utf-8"), params)
        if unfilled:
            sys.exit("Unfilled placeholder(s): " + ", ".join(unfilled)
                     + "\nPass a value for each with --param NAME=VALUE.")

    import snowflake.connector

    config = load_config()
    conn = snowflake.connector.connect(**config)
    try:
        if args.check:
            ok = run_checks(conn, files, params)
        else:
            run_one(conn, sql_text, args.limit, args.csv)
            ok = True
    finally:
        conn.close()
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
