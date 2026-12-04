CREATE OR REPLACE VIEW complaints.case_detail AS
SELECT f.complaint_id, f.received, f.forwarded, c.name AS company,
       t.product, t.issue, f.timely, r.batch_id, b.source_name
FROM complaints.fact_complaint f
JOIN complaints.company c USING (company_id)
JOIN complaints.topic t USING (topic_id)
JOIN complaints.raw_complaint r USING (raw_id)
JOIN complaints.batch b USING (batch_id);

CREATE OR REPLACE VIEW complaints.weekly_issue AS
WITH weekly AS (
    SELECT date_trunc('week', received::timestamp)::date AS week_start,
           topic_id, COUNT(*) AS complaint_count,
           COUNT(timely) AS known_responses,
           COUNT(*) FILTER (WHERE timely IS FALSE) AS late_responses
    FROM complaints.fact_complaint
    GROUP BY 1, 2
),
calendar AS (
    SELECT generate_series(MIN(week_start)::timestamp,
                           MAX(week_start)::timestamp,
                           interval '1 week')::date AS week_start
    FROM weekly
),
filled AS (
    SELECT cal.week_start, t.product, t.issue,
           COALESCE(w.complaint_count, 0) AS complaint_count,
           COALESCE(w.known_responses, 0) AS known_responses,
           COALESCE(w.late_responses, 0) AS late_responses
    FROM calendar cal
    CROSS JOIN complaints.topic t
    LEFT JOIN weekly w ON w.week_start = cal.week_start AND w.topic_id = t.topic_id
),
trends AS (
    SELECT *,
           LAG(complaint_count) OVER timeline AS previous_week_count,
           LEAD(complaint_count) OVER timeline AS next_week_count,
           SUM(late_responses) OVER rolling AS four_week_late,
           SUM(known_responses) OVER rolling AS four_week_known
    FROM filled
    WINDOW timeline AS (PARTITION BY product, issue ORDER BY week_start),
           rolling AS (timeline ROWS BETWEEN 3 PRECEDING AND CURRENT ROW)
)
SELECT week_start, product, issue, complaint_count, previous_week_count, next_week_count,
       complaint_count - previous_week_count AS weekly_change,
       known_responses, late_responses, complaint_count - known_responses AS unknown_responses,
       ROUND(100.0 * late_responses / NULLIF(known_responses, 0), 2) AS late_pct,
       ROUND(100.0 * four_week_late / NULLIF(four_week_known, 0), 2) AS rolling_late_pct
FROM trends;

CREATE OR REPLACE VIEW complaints.company_weekly AS
SELECT date_trunc('week', received::timestamp)::date AS week_start,
       company, product, COUNT(*) AS complaints,
       COUNT(timely) AS known_responses,
       COUNT(*) FILTER (WHERE timely IS FALSE) AS late_responses,
       ROUND(100.0 * COUNT(*) FILTER (WHERE timely IS FALSE)
             / NULLIF(COUNT(timely), 0), 2) AS late_pct
FROM complaints.case_detail
GROUP BY 1, 2, 3;
