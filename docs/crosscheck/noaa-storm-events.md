# Cross-check: noaa-storm-events

New gold (DuckDB over models/noaa-storm-events/views.sql, HF jonsandmann/noaa-storm-events at 723c40f) against the old audited gold (open-bi-bench expected/noaa-storm-events.json, dev keys, and expected/natural/noaa-storm-events.json), compared with the scorer's rules.

The HF files hold the same rows as the old pinned inputs (StormEvents details and fatalities, d2024 and d2025, vintage c20261119): every column HF keeps is equal row for row (143,307 event rows, 2,074 fatality rows) once a blank cell is read the same way (HF stores an empty string where DuckDB's CSV reader gives NULL; the views treat both as blank). So every figure must match.

| task | reading | old rows | match | reason if no |
|---|---|---|---|---|
| noaa-storm-events-01-n | answer: Events of type Hail that began in 2024 | 1 | yes |  |
| noaa-storm-events-01-n | answer: Hail over land and water: Hail plus Marine Hail events that began in 2024 | 1 | yes |  |
| noaa-storm-events-01-n | trap: Storm episodes (storm systems) with hail instead of events (wrong: the question counts events) | 1 | yes |  |
| noaa-storm-events-01-n | trap: Hail events that began in 2025 (wrong year) | 1 | yes |  |
| noaa-storm-events-01 | answer: Events of type Hail that began in 2024 | 1 | yes |  |
| noaa-storm-events-01 | trap: Storm episodes (storm systems) with hail instead of events (wrong: the question counts events) | 1 | yes |  |
| noaa-storm-events-01 | trap: Hail events that began in 2025 (wrong year) | 1 | yes |  |
| noaa-storm-events-04-n | answer: Property damage by the quarter the event began, vs the same quarter of 2024, change as a fraction | 4 | yes |  |
| noaa-storm-events-04-n | trap: Each quarter against the quarter before it (wrong: the question asks for the same quarter a year earlier) | 4 | yes |  |
| noaa-storm-events-04 | answer: Property damage by the quarter the event began, vs the same quarter of 2024, change as a fraction | 4 | yes |  |
| noaa-storm-events-04 | trap: Each quarter against the quarter before it (wrong: the question asks for the same quarter a year earlier) | 4 | yes |  |
| noaa-storm-events-07-n | answer: Events that began in 2025 with a property damage figure on record (a reported $0 counts, a blank is unknown and left out), count and average per event group | 7 | yes |  |
| noaa-storm-events-07-n | trap: A blank damage cell counted as $0 (wrong: blank means unknown, not no damage) | 7 | yes |  |
| noaa-storm-events-07-n | trap: Only figures above $0 (wrong: a reported $0 is a figure on record) | 6 | yes |  |
| noaa-storm-events-07 | answer: Events that began in 2025 with a property damage figure on record (a reported $0 counts, a blank is unknown and left out), count and average per event group | 7 | yes |  |
| noaa-storm-events-07 | trap: A blank damage cell counted as $0 (wrong: blank means unknown, not no damage) | 7 | yes |  |
| noaa-storm-events-07 | trap: Only figures above $0 (wrong: a reported $0 is a figure on record) | 6 | yes |  |
| noaa-storm-events-15-n | answer: Events that began in 2025 with a property damage figure on record (a reported $0 counts, a blank is unknown and left out), count and average per event group | 7 | yes |  |
| noaa-storm-events-15-n | trap: A blank damage cell counted as $0 (wrong: blank means unknown, not no damage) | 7 | yes |  |
| noaa-storm-events-15-n | trap: Only figures above $0 (wrong: a reported $0 is a figure on record) | 6 | yes |  |
| noaa-storm-events-15 | answer: Events that began in 2025 with a property damage figure on record (a reported $0 counts, a blank is unknown and left out), count and average per event group | 7 | yes |  |
| noaa-storm-events-15 | trap: A blank damage cell counted as $0 (wrong: blank means unknown, not no damage) | 7 | yes |  |
| noaa-storm-events-15 | trap: Only figures above $0 (wrong: a reported $0 is a figure on record) | 6 | yes |  |

Result: every reading matches the old audited gold.
