# NOAA Storm Events

Every storm event the US National Weather Service recorded for 2024 and 2025, from NOAA's Storm Events Database
(the file version built on 19 Nov 2026): 143,307 events and 2,074 people in the fatalities file. An event is one
county or zone piece of a storm, so one storm system (an "episode") is usually several events. Each event has the day
it began and ended, its state, its type (Hail, Tornado, Flash Flood and so on), its property and crop damage, its
deaths and injuries, and for tornadoes the rating and path length.

The data is on Hugging Face: [jonsandmann/noaa-storm-events](https://huggingface.co/datasets/jonsandmann/noaa-storm-events)
(`data/details.parquet`, `data/fatalities.parquet`), the columns the model uses from NOAA's own yearly files.

## Rules the numbers rest on

- **A blank damage cell is unknown, not $0.** It is left out of sums, counts and averages. A reported $0 is a real figure.
- Damage is published as text with a letter: K thousands, M millions, B billions, H hundreds (`1.60B` = $1,600,000,000).
- An event belongs to the year, quarter and month of the day it **began** (the `date` table). `end_date` and
  `fatality_date` are separate calendars for the day it ended and the day a person died.
- **Deaths** (on the event rows) and **fatality records** (the fatalities file) are two counts of nearly the same
  people that disagree slightly; never add them.
- Event groups (Convective, Flood, Winter, Tropical, Heat and drought, Wind, Other) are a label over NOAA's event types.
- A blank tornado rating is `None`; `EFU` means the tornado could not be rated.

## Tables

| Table | What it holds |
|---|---|
| `fact_event` | Fact table: NOAA Storm Events details, one row per event id (the county or zone segment of a storm), from the latest vintage of each data year loaded. |
| `fact_fatality` | Fact table: NOAA Storm Events fatalities file, one row per fatality id (a person who died), from the latest vintage of each data year loaded. |
| `date` | Event begin calendar: one row per day from 1 January of FirstYear to 31 December of LastYear. |
| `end_date` | Event end calendar: the same days as Date, as a separate marked date table. |
| `fatality_date` | Fatality calendar: the same days as Date, as a separate marked date table. |
| `state` | Where NOAA files the event: the 50 states and the District of Columbia, the territories (Puerto Rico, Virgin Islands, Guam, American Samoa), and marine areas (Atlantic North and South, Gulf of Mexico, the Great Lakes, Gulf of Alaska, E Pacific and others). |
| `event_type` | NOAA's event types (Directive 10-1605), one row per type present in the loaded files, with a broad group for filtering. |
| `area_type` | Whether NOAA filed the event against a county or a forecast zone. |
| `tornado_scale` | Tornado intensity rating (Enhanced Fujita, or Fujita for older years). |
| `fatality_profile` | Who died and where, one row per combination present in the fatalities file: direct or indirect, NOAA's place class (vehicle, outside, permanent home and so on, never a street address) and sex. |

`fact_event` also carries `state_fips`, which only the `state` table reads.

## Metrics

| Metric | SQL | What it means |
|---|---|---|
| `events` | `COUNT(fact_event.event_id)` | Storm events (event ids) in the filter context. |
| `episodes` | `COUNT(DISTINCT fact_event.episode_id)` | Storm systems (distinct episode ids) in the filter context. |
| `states_in_scope` | `COUNT(DISTINCT fact_event.state)` | States, territories and marine areas with at least one event in the filter context. |
| `property_damage` | `SUM(fact_event.property_damage_usd)` | Reported property damage in US dollars. |
| `crop_damage` | `SUM(fact_event.crop_damage_usd)` | Reported crop damage in US dollars. |
| `total_damage` | `SUM(COALESCE(fact_event.property_damage_usd, 0) + COALESCE(fact_event.crop_damage_usd, 0))` | Property plus crop damage, row by row, with a blank cell counted as nothing. |
| `events_with_property_damage` | `COUNT(fact_event.event_id) FILTER (WHERE fact_event.property_damage_usd > 0)` | Events with a property damage figure above zero. |
| `damage_per_event` | `SUM(COALESCE(fact_event.property_damage_usd, 0) + COALESCE(fact_event.crop_damage_usd, 0)) / NULLIF(COUNT(fact_event.event_id), 0)` | Total damage divided by every event in the filter context, including events with no damage figure. |
| `deaths` | `SUM(COALESCE(fact_event.deaths_direct, 0) + COALESCE(fact_event.deaths_indirect, 0))` | Direct plus indirect deaths recorded on the event rows. |
| `direct_deaths` | `SUM(fact_event.deaths_direct)` | Direct deaths recorded on the event rows (caused by the weather itself). |
| `indirect_deaths` | `SUM(fact_event.deaths_indirect)` | Indirect deaths recorded on the event rows (related to the event, for example a road crash). |
| `injuries` | `SUM(COALESCE(fact_event.injuries_direct, 0) + COALESCE(fact_event.injuries_indirect, 0))` | Direct plus indirect injuries recorded on the event rows. |
| `events_with_a_death` | `COUNT(fact_event.event_id) FILTER (WHERE COALESCE(fact_event.deaths_direct, 0) + COALESCE(fact_event.deaths_indirect, 0) > 0)` | Events with at least one direct or indirect death on the row. |
| `tornadoes` | `COUNT(fact_event.event_id) FILTER (WHERE fact_event.event_type = 'Tornado')` | Tornado events in the filter context. |
| `ef2_or_stronger` | `COUNT(fact_event.event_id) FILTER (WHERE fact_event.event_type = 'Tornado' AND fact_event.tornado_scale IN ('EF2', 'EF3', 'EF4', 'EF5', 'F2', 'F3', 'F4', 'F5'))` | Tornadoes rated EF2 or stronger (or F2 and up in older years). |
| `tornado_path_miles` | `SUM(fact_event.tornado_length_miles) FILTER (WHERE fact_event.event_type = 'Tornado')` | Sum of tornado path lengths in miles. |
| `average_magnitude` | `CASE WHEN COUNT(DISTINCT fact_event.event_type) = 1 THEN AVG(fact_event.magnitude) END` | Mean of the magnitude column. |
| `blank_property_cells` | `COUNT(fact_event.event_id) FILTER (WHERE fact_event.property_damage_usd IS NULL)` | Event rows whose property damage cell is blank (unknown, kept out of the sums, not counted as zero). |
| `last_begin_date` | `MAX(fact_event.begin_date)` | Latest event begin date in the model, ignoring every filter. |
| `file_vintage` | `MAX(fact_event.file_built)` | Creation date of the newest file loaded (the c date in the file name). |
| `fatality_records` | `COUNT(fact_fatality.fatality_id)` | People in the fatalities file. |
| `direct_fatality_records` | `COUNT(fact_fatality.fatality_id) FILTER (WHERE fact_fatality.profile_key LIKE 'Direct&#124;%')` | Fatality records whose type is Direct. |
| `indirect_fatality_records` | `COUNT(fact_fatality.fatality_id) FILTER (WHERE fact_fatality.profile_key LIKE 'Indirect&#124;%')` | Fatality records whose type is Indirect. |
| `median_age_at_death` | `MEDIAN(fact_fatality.age)` | Median age of the people in the fatality records in context that have an age. |

## What OSI can't express here

- **Prior-year and year-over-year measures** (Events prior year, Events YoY %, Property damage prior year, Property
  damage YoY %): they shift the date filter back one year, over only the days that have data now. OSI metrics are a
  single aggregate with no way to move the time filter, so they are left out. Compute them by grouping by year and
  joining the year before (task noaa-storm-events-04 does this).
- **Year-to-date measures** (Events YTD, Property damage YTD): a running total from 1 January to the period in view,
  blank after the last loaded day. Left out for the same reason.
- **Last begin date** ignores every filter in the original model; the OSI metric is the latest begin date of whatever is
  being grouped.
- **Average magnitude** is blank in the original unless one event type is picked (hail is inches, wind is knots). The
  OSI metric checks the event types in the rows it is computed over instead, so it cannot tell "one type picked" from
  "only one type happened to have rows".
- **File vintage** ignores every filter in the original model; the OSI metric is the newest file date of whatever is
  being grouped.
- **Filters on another table:** an OSI filter can only read the metric's own table. EF2 or stronger is written with the
  rating names on the event row (EF2 to EF5, F2 to F5) instead of the tornado scale table's number; direct and indirect
  fatality records read the type from the fatality row's profile key instead of the profile table.
- **Citation** is a text label built with the file vintage, not a number; left out (the vintage is the `file_vintage`
  metric).

## Licence

Public domain: NOAA National Centers for Environmental Information, Storm Events Database, a US government work.
Cite "NOAA National Centers for Environmental Information, Storm Events Database".
