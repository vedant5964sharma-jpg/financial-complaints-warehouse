-- Which issues contributed most to a weekly increase?
SELECT week_start, product, issue, weekly_change,
       DENSE_RANK() OVER (
           PARTITION BY week_start, product ORDER BY weekly_change DESC
       ) AS contribution_rank
FROM complaints.weekly_issue
WHERE weekly_change > 0
ORDER BY week_start DESC, product, contribution_rank, issue;

-- Find late cases for the week beginning January 20, 2025.
SELECT complaint_id, received, company, issue, batch_id
FROM complaints.case_detail
WHERE received >= DATE '2025-01-20'
  AND received < DATE '2025-01-27'
  AND timely IS FALSE
ORDER BY received, complaint_id;

-- Reconcile all report rows against the fact table.
SELECT (SELECT COUNT(*) FROM complaints.fact_complaint) AS fact_rows,
       (SELECT COALESCE(SUM(complaint_count), 0) FROM complaints.weekly_issue) AS report_rows;

-- Compare reporting and warehouse counts by week.
WITH fact_totals AS (
    SELECT date_trunc('week', received::timestamp)::date AS week_start,
           COUNT(*) AS cases
    FROM complaints.fact_complaint
    GROUP BY 1
),
report_totals AS (
    SELECT week_start, SUM(complaint_count) AS cases
    FROM complaints.weekly_issue
    GROUP BY week_start
)
SELECT week_start, f.cases AS warehouse_cases, r.cases AS report_cases
FROM fact_totals f
FULL OUTER JOIN report_totals r USING (week_start)
WHERE COALESCE(f.cases, 0) <> COALESCE(r.cases, 0);

-- Audit complaint IDs observed in raw data without a current warehouse fact.
-- This includes rejected and conflicting IDs. A later valid version can resolve an ID.
WITH raw_ids AS (
    SELECT CASE WHEN pg_input_is_valid(trim(complaint_id), 'bigint')
                THEN trim(complaint_id)::bigint END AS complaint_id
    FROM complaints.raw_complaint
)
SELECT complaint_id FROM raw_ids WHERE complaint_id IS NOT NULL
EXCEPT
SELECT complaint_id FROM complaints.fact_complaint;

-- Find recurring late-response issues for operations follow-up.
SELECT product, issue, COUNT(*) AS late_cases
FROM complaints.case_detail
WHERE timely IS FALSE
GROUP BY product, issue
HAVING COUNT(*) >= 2
ORDER BY late_cases DESC, product, issue;
