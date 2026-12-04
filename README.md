# Financial Complaints & Response Monitoring Warehouse

A PostgreSQL portfolio project that turns consumer complaint exports into a weekly operations report. The main questions are which issues drove a weekly increase, where late responses are concentrated, and which cases explain the totals.

## Quick start

Use PostgreSQL 16 or newer, the matching `psql` client, and a new database. Python 3 is used only to prepare an official export.

```bash
createdb complaints_warehouse
export DATABASE_URL=postgresql:///complaints_warehouse
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -f sql/schema.sql -f sql/reports.sql
./load.sh data/demo.csv
./load.sh data/demo.csv
psql "$DATABASE_URL" -X -v ON_ERROR_STOP=1 -f tests/smoke.sql -f sql/analysis.sql
```

The synthetic five-case demo includes a repeated row, a week with zero complaints, and an unknown response flag. The fact and report counts should both be five after either load. Billing should increase by two in the week of January 20, 2025.

For real data, download a filtered CSV export from the [CFPB Consumer Complaint Database](https://www.consumerfinance.gov/data-research/consumer-complaints/), ideally one product and a fixed period. Initialize a fresh database with the schema and reports commands above, then load the export.

```bash
python3 prepare_csv.py complaints.csv > normalized.csv
./load.sh normalized.csv
```

## How the SQL works

- `schema.sql` defines keys, constraints, and an index for topic and date filtering.
- `load.sql` stores the original normalized rows, validates types, collapses identical records, and skips conflicting valid versions within a batch. Later batches can correct earlier facts. Import batches must be submitted in source order. Reruns preserve the facts and retain a new raw audit batch.
- `reports.sql` uses joins, grouped counts, conditional aggregation, and a weekly calendar. `LAG` and `LEAD` compare adjacent weeks, and a four-week window sums late and known responses separately before dividing.
- `analysis.sql` uses `DENSE_RANK` to rank issue contributions, drills to complaint IDs, and reconciles counts.

Weeks start on Monday and are based on the received date. Late-response rate divides late cases by cases with a known flag. A zero denominator produces NULL. The rolling rate uses available weeks at the start of the series. Review reporting periods for incomplete weeks before comparing volumes. The CFPB flag measures reported timeliness. The published fields support forwarding delay but lack an exact response timestamp. Published complaint volumes reflect coverage and company size as well as consumer experience.

## Example findings from the demo

- Billing complaints rose from zero to two in the week of January 20, 2025. The late case was complaint 2.
- The same week had one fees complaint with an unknown response flag. The report leaves that issue’s late-response rate blank because there are no known responses.
- Billing had one late response out of three known responses across the available weeks through January 20, giving a rolling rate of 33.33%.

The smoke check verifies these reporting rules, raw audit counts, and fact-table totals after running the same import twice. Use `EXPLAIN (ANALYZE, BUFFERS)` before a drill-down query on a larger export to see whether PostgreSQL uses the topic and date index.
