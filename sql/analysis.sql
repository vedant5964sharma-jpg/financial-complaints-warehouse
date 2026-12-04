-- Which issues contributed most to a weekly increase?
SELECT week_start, product, issue, weekly_change,
       DENSE_RANK() OVER (
           PARTITION BY week_start, product ORDER BY weekly_change DESC
       ) AS contribution_rank
FROM complaints.weekly_issue
WHERE weekly_change > 0
ORDER BY week_start DESC, product, contribution_rank, issue;

-- Find late cases from the demo reporting week.
SELECT complaint_id, received, company, issue, batch_id
FROM complaints.case_detail
WHERE received >= DATE '2025-01-20'
  AND received < DATE '2025-01-27'
  AND timely IS FALSE
ORDER BY received, complaint_id;

-- Reconcile all report rows against the fact table.
SELECT (SELECT COUNT(*) FROM complaints.fact_complaint) AS fact_rows,
       (SELECT COALESCE(SUM(complaint_count), 0) FROM complaints.weekly_issue) AS report_rows;
