# Local SQL Testing

`run_sql.py` runs `.sql` files from this repo against your Illuminate Snowflake account,
for testing a query before you commit it. It can also fill in `{placeholder}` values,
save results to a CSV file, and check that every query still compiles without running
any of them.

## Set up (one time)

1. Install dependencies:
   ```
   pip install -r scripts/requirements.txt
   ```
2. Copy `.env.example` (repo root) to `.env` and fill in your values.
   `.env` is gitignored, so it is never committed.
   See [docs/Illuminate_Snowflake_Connection_Info.md](../docs/Illuminate_Snowflake_Connection_Info.md)
   for where to find each value in Illuminate.

## Run a query

To see the first rows of a query's results, give the file:

```
python scripts/run_sql.py SQL/unique_instructors_by_term.sql
python scripts/run_sql.py SQL/unique_instructors_by_term.sql --limit 20
```

It prints the result set (first 50 rows by default) as a text table. If a file holds
more than one statement, all of them run and the last one's results are printed.

## Fill in placeholders

A few queries use `{name}` placeholders instead of a `params` CTE. To fill them in,
pass `--param name=value` once for each placeholder:

```
python scripts/run_sql.py SQL/instructor_discussion_submissions.sql --param course_number=BIO-210 --param start_date=2026-01-01 --param end_date=2026-05-31
```

If a placeholder is left unfilled, the script stops and lists the missing names before it
connects.

## Save results to a CSV file

To keep every row rather than a preview, add `--csv` with a file path:

```
python scripts/run_sql.py SQL/student_engagement_by_term.sql --csv local/engagement.csv
```

The file is written as UTF-8 (with a byte order mark, so Excel opens it correctly) and
holds all rows; `--limit` doesn't apply. Write it under `local/`, which is gitignored, so
results with student data are never committed.

## Check that queries compile

After a schema change or a bulk edit, check that queries still compile with `--check`.
It runs Snowflake `EXPLAIN` on each statement, which compiles the query without running
it, so it returns no data and costs almost nothing. Give files, folders or both:

```
python scripts/run_sql.py --check SQL
python scripts/run_sql.py --check SQL/AI SQL/basic_login_activity.sql
```

It prints one line per file, then a summary, and exits with status 1 if any file fails.

## Reference

### Options

| Option | Default | What it does |
|---|---|---|
| `sql_files` | (required) | One `.sql` file to run. With `--check`, any number of files and folders; folders are searched recursively for `.sql` files. |
| `--limit N` | `50` | Rows to print. Ignored with `--csv` and `--check`. |
| `--param NAME=VALUE` | none | Replaces every `{NAME}` in the file with `VALUE`. Repeat for each placeholder. Works with `--check` too. |
| `--csv PATH` | none | Writes all result rows to `PATH` instead of printing them. Can't be combined with `--check`. |
| `--check` | off | Compiles each statement with `EXPLAIN` instead of running it. |

### `--check` results

| Result | Meaning |
|---|---|
| `OK` | Every statement compiled. |
| `OK (N statements)` | Compiled, but the file holds more than one statement. Usually a leftover or duplicate query; check the file. |
| `SKIP: needs --param ...` | The file has unfilled `{placeholders}`. Pass `--param` values to check it. |
| `SKIP: not a query` | A statement other than `SELECT` or `WITH`. `--check` never runs these, so it never changes anything. |
| `FAIL: <error>` | Snowflake couldn't compile a statement; its error follows, on one line and cut to 200 characters. |
