\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path = complaints, public;
-- Serialize loads so older transactions cannot overwrite newer ones.
LOCK TABLE batch IN SHARE ROW EXCLUSIVE MODE;

CREATE TEMP TABLE incoming (
    complaint_id text, received text, forwarded text,
    company text, product text, issue text, timely text
) ON COMMIT DROP;
\copy incoming FROM PSTDIN WITH (FORMAT csv, HEADER true)

INSERT INTO batch (source_name) VALUES (:'source') RETURNING batch_id \gset

INSERT INTO raw_complaint (batch_id, complaint_id, received, forwarded, company, product, issue, timely)
SELECT :batch_id, complaint_id, received, forwarded, company, product, issue, timely
FROM incoming;

-- Cast valid fields. Retain bad input in raw_complaint for review.
CREATE TEMP TABLE parsed ON COMMIT DROP AS
SELECT raw_id,
       CASE WHEN pg_input_is_valid(trim(complaint_id), 'bigint')
            THEN trim(complaint_id)::bigint END AS complaint_id,
       CASE WHEN received ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                 AND pg_input_is_valid(received, 'date') THEN received::date END AS received,
       CASE WHEN forwarded ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
                 AND pg_input_is_valid(forwarded, 'date') THEN forwarded::date END AS forwarded,
       NULLIF(trim(forwarded), '') IS NOT NULL AS has_forwarded,
       NULLIF(trim(company), '') AS company,
       NULLIF(trim(product), '') AS product,
       COALESCE(NULLIF(trim(issue), ''), 'Unknown') AS issue,
       CASE lower(trim(timely)) WHEN 'yes' THEN true WHEN 'no' THEN false END AS timely
FROM raw_complaint
WHERE batch_id = :batch_id;

-- Collapse identical rows and exclude IDs with conflicting valid values.
CREATE TEMP TABLE clean ON COMMIT DROP AS
WITH versions AS (
    SELECT complaint_id, received, forwarded, company, product, issue, timely,
           MAX(raw_id) AS raw_id
    FROM parsed
    WHERE complaint_id > 0 AND received IS NOT NULL
      AND company IS NOT NULL AND product IS NOT NULL
      AND (NOT has_forwarded OR forwarded >= received)
    GROUP BY complaint_id, received, forwarded, company, product, issue, timely
)
SELECT *
FROM versions
WHERE complaint_id IN (
    SELECT complaint_id FROM versions GROUP BY complaint_id HAVING COUNT(*) = 1
);

INSERT INTO company (name) SELECT DISTINCT company FROM clean ON CONFLICT DO NOTHING;
INSERT INTO topic (product, issue) SELECT DISTINCT product, issue FROM clean ON CONFLICT DO NOTHING;

INSERT INTO fact_complaint AS current_fact
    (complaint_id, received, forwarded, company_id, topic_id, timely, raw_id)
SELECT c.complaint_id, c.received, c.forwarded, co.company_id, t.topic_id, c.timely, c.raw_id
FROM clean c
JOIN company co ON co.name = c.company
JOIN topic t ON t.product = c.product AND t.issue = c.issue
ON CONFLICT (complaint_id) DO UPDATE
SET received = EXCLUDED.received, forwarded = EXCLUDED.forwarded,
    company_id = EXCLUDED.company_id, topic_id = EXCLUDED.topic_id,
    timely = EXCLUDED.timely, raw_id = EXCLUDED.raw_id
WHERE (current_fact.received, current_fact.forwarded, current_fact.company_id,
       current_fact.topic_id, current_fact.timely)
      IS DISTINCT FROM
      (EXCLUDED.received, EXCLUDED.forwarded, EXCLUDED.company_id,
       EXCLUDED.topic_id, EXCLUDED.timely);

SELECT :batch_id AS batch_id,
       (SELECT COUNT(*) FROM incoming) AS raw_rows,
       (SELECT COUNT(*) FROM clean) AS accepted_ids;
COMMIT;
