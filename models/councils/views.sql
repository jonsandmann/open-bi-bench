-- Council votes: the eight tables of the model as DuckDB views over the Hugging Face files
-- (jonsandmann/council-votes). Built the way the model's prep step builds them: meeting dates carried onto
-- items and votes, roll-call columns from item_votes, '(blank)' where a vote value is empty, and each city and
-- matter's dollar figure counted once (first decided appearance in file order).

CREATE VIEW fact_meeting AS
SELECT city || '|' || meeting_id AS meeting_key, city, meeting_date, body
FROM read_parquet('${DATA}/meetings.parquet');

CREATE VIEW fact_item AS
WITH it AS (
    SELECT i.*, i.file_row_number AS rn, m.meeting_date
    FROM read_parquet('${DATA}/items.parquet', file_row_number = true) i
    JOIN read_parquet('${DATA}/meetings.parquet') m USING (city, meeting_id)
),
money_first AS (
    SELECT city, item_id FROM (
        SELECT city, item_id,
               row_number() OVER (PARTITION BY city, coalesce(matter_id, item_id) ORDER BY rn) AS r
        FROM it WHERE decided = 1 AND money_usd IS NOT NULL)
    WHERE r = 1
)
SELECT it.city || '|' || it.item_id AS item_key,
       it.city,
       it.meeting_date,
       it.topic,
       CAST(it.decided AS INTEGER) AS decided,
       CAST(it.consent AS INTEGER) AS consent,
       CAST(round(it.money_usd, 4) AS DECIMAL(19, 4)) AS money_usd,
       CASE WHEN f.item_id IS NOT NULL
             AND NOT ((it.city = 'oakland' AND it.money_usd = 11250000000)
                   OR (it.city = 'boston' AND it.money_usd = 558700000))
            THEN CAST(round(it.money_usd, 4) AS DECIMAL(19, 4)) END AS money_counted,
       CASE WHEN iv.item_id IS NOT NULL THEN it.city || '|' || iv.roll_call_id END AS roll_call_key,
       CAST(iv.block_size AS INTEGER) AS block_size,
       CAST(iv.unanimous AS INTEGER) AS unanimous
FROM it
LEFT JOIN money_first f ON f.city = it.city AND f.item_id = it.item_id
LEFT JOIN read_parquet('${DATA}/item_votes.parquet') iv ON iv.city = it.city AND iv.item_id = it.item_id;

CREATE VIEW fact_vote AS
SELECT v.city || '|' || v.vote_id AS vote_key,
       v.city || '|' || v.item_id AS item_key,
       v.city || '|' || v.person_id AS member_key,
       v.city,
       m.meeting_date,
       i.topic,
       CAST(i.consent AS INTEGER) AS consent,
       coalesce(nullif(v.vote_value, ''), '(blank)') AS vote_value
FROM read_parquet('${DATA}/votes.parquet') v
JOIN read_parquet('${DATA}/items.parquet') i USING (city, item_id)
JOIN read_parquet('${DATA}/meetings.parquet') m ON m.city = v.city AND m.meeting_id = v.meeting_id;

CREATE VIEW member AS
SELECT city || '|' || person_id AS member_key, max(person_name) AS member, city AS member_city
FROM read_parquet('${DATA}/votes.parquet')
GROUP BY city, person_id;

CREATE VIEW city AS
SELECT * FROM (VALUES
    ('seattle', 'Seattle, WA', 'WA', 'one per item', true, 'full: 42 meetings'),
    ('bellevue', 'Bellevue, WA', 'WA', 'none', false, 'agenda only: 47 meetings, no actions or votes'),
    ('oakland', 'Oakland, CA', 'CA', 'blocks', true, 'full: 21 meetings; latest weeks provisional (draft minutes)'),
    ('boston', 'Boston, MA', 'MA', 'none (voice votes)', true, 'full: 32 council meetings, no roll calls'),
    ('madison', 'Madison, WI', 'WI', 'contested only', true, 'full: 25 meetings; roll calls only when contested'),
    ('denver', 'Denver, CO', 'CO', 'blocks', true, 'partial: items for 26 of 49 meetings (to 2026-06-01)'),
    ('phoenix', 'Phoenix, AZ', 'AZ', 'blocks', true, 'partial: items for 5 of 22 meetings (Dec 2025 to Feb 2026)'),
    ('sanjose', 'San José, CA', 'CA', 'none', false, 'agenda only: 57 meetings, no actions or votes')
) AS t(city, city_name, state, roll_call_practice, records_actions, coverage);

CREATE VIEW topic AS
SELECT topic, array_to_string(list_transform(string_split(topic, ' '), lambda w: upper(w[1]) || w[2:]), ' ') AS topic_label, topic_order
FROM (SELECT unnest(['procedural', 'budget', 'tax', 'contract', 'appointment', 'housing', 'homelessness',
                     'transportation', 'land use', 'utilities', 'parks', 'public safety', 'infrastructure',
                     'environment', 'health', 'education', 'labor', 'arts', 'equity', 'other']) AS topic,
             generate_subscripts(['procedural', 'budget', 'tax', 'contract', 'appointment', 'housing', 'homelessness',
                     'transportation', 'land use', 'utilities', 'parks', 'public safety', 'infrastructure',
                     'environment', 'health', 'education', 'labor', 'arts', 'equity', 'other'], 1) AS topic_order);

CREATE VIEW vote_value AS
SELECT * FROM (VALUES
    ('In Favor', 'Yes', 1), ('Aye', 'Yes', 1), ('Yes', 'Yes', 1),
    ('Opposed', 'No', 2), ('No', 'No', 2), ('Nay', 'No', 2),
    ('Abstain', 'Abstain', 3), ('Abstained', 'Abstain', 3), ('Disqualified', 'Abstain', 3), ('Non Voting', 'Abstain', 3),
    ('Absent', 'Absent', 4), ('Absent(NV)', 'Absent', 4), ('Excused', 'Absent', 4), ('Late Arv(NV)', 'Absent', 4),
    ('Conflict', 'Other', 5), ('(blank)', 'Other', 5)
) AS t(vote_value, vote_group, vote_group_order);

CREATE VIEW date AS
SELECT CAST(d AS DATE) AS date,
       year(d) AS year,
       'Q' || quarter(d) AS quarter,
       quarter(d) AS quarter_number,
       year(d) || ' Q' || quarter(d) AS year_quarter,
       year(d) * 10 + quarter(d) AS year_quarter_number,
       strftime(d, '%B') AS month,
       strftime(d, '%b') AS month_short,
       month(d) AS month_number,
       strftime(d, '%Y-%m') AS year_month,
       year(d) * 100 + month(d) AS year_month_sort,
       CAST(date_trunc('month', d) AS DATE) AS month_start
FROM range(DATE '2025-11-01', DATE '2027-01-01', INTERVAL 1 DAY) t(d);
