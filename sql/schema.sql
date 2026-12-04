CREATE SCHEMA IF NOT EXISTS complaints;

CREATE TABLE IF NOT EXISTS complaints.batch (
    batch_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_name text NOT NULL,
    loaded_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS complaints.raw_complaint (
    raw_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    batch_id bigint NOT NULL REFERENCES complaints.batch,
    complaint_id text,
    received text,
    forwarded text,
    company text,
    product text,
    issue text,
    timely text
);

CREATE TABLE IF NOT EXISTS complaints.company (
    company_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS complaints.topic (
    topic_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product text NOT NULL,
    issue text NOT NULL,
    UNIQUE (product, issue)
);

CREATE TABLE IF NOT EXISTS complaints.fact_complaint (
    complaint_id bigint PRIMARY KEY CHECK (complaint_id > 0),
    received date NOT NULL,
    forwarded date CHECK (forwarded >= received),
    company_id bigint NOT NULL REFERENCES complaints.company,
    topic_id bigint NOT NULL REFERENCES complaints.topic,
    timely boolean,
    raw_id bigint NOT NULL REFERENCES complaints.raw_complaint
);

CREATE INDEX IF NOT EXISTS complaint_topic_date
    ON complaints.fact_complaint (topic_id, received);
