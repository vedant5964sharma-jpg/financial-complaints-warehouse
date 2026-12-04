-- Run after loading data/demo.csv twice into an empty warehouse.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM complaints.fact_complaint) <> 5 THEN
        RAISE EXCEPTION 'Expected five unique complaints after reloading the demo';
    END IF;

    IF (SELECT COUNT(*) FROM complaints.raw_complaint) <> 12 THEN
        RAISE EXCEPTION 'Expected both six-row raw batches in the audit history';
    END IF;

    IF (SELECT SUM(complaint_count) FROM complaints.weekly_issue) IS DISTINCT FROM 5 THEN
        RAISE EXCEPTION 'Weekly report and warehouse totals differ';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM complaints.weekly_issue
        WHERE product = 'Credit card' AND issue = 'Billing'
          AND week_start = DATE '2025-01-20'
          AND complaint_count = 2 AND previous_week_count = 0
          AND next_week_count = 0 AND weekly_change = 2
          AND rolling_late_pct = 33.33
    ) THEN
        RAISE EXCEPTION 'Billing trend failed the demo check';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM complaints.weekly_issue
        WHERE issue = 'Fees' AND week_start = DATE '2025-01-20'
          AND unknown_responses = 1 AND late_pct IS NULL
    ) THEN
        RAISE EXCEPTION 'Unknown response should be excluded from the denominator';
    END IF;
END
$$;
