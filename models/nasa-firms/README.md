# NASA FIRMS active fires (Portugal, 2024 and 2025)

Satellite fire detections over Portugal from NASA's Fire Information for Resource Management System (FIRMS). Each row
is one hotspot pixel seen on one satellite overpass, with its fire radiative power (FRP, in megawatts), confidence and
hotspot type. Three products look at the same ground: VIIRS on NOAA-20, VIIRS on Suomi NPP, and MODIS on the Terra and
Aqua satellites. 59,568 detections in all (NOAA-20 25,872, Suomi NPP 25,678, MODIS 8,018).

Data: one file, `detections.parquet`, from the Hugging Face dataset `jonsandmann/nasa-firms` (pinned in
`data/sources/nasa-firms.json`). It holds the same rows as NASA's six country yearly CSVs for Portugal (three products,
2024 and 2025).

## Things to know before you count

- **A detection is not a fire.** The same fire shows up on every overpass and in every product. Never add the three
  products together: count one product at a time. The original model uses VIIRS NOAA-20 when nobody picks a product.
- **MODIS is one product on two satellites**, Terra (morning) and Aqua (afternoon). Count them together as MODIS.
- **Dates are UTC.** Portugal is UTC+1 in summer, so a detection at 23:30 UTC is already the next day locally.
- **FRP is pixel power, not fire size.** VIIRS (375 m pixels) and MODIS (1 km pixels) totals are not comparable.
- **A daily average counts every day**, with days that had no detection as zero.
- **Every hotspot type is counted** by default (vegetation fires, static land sources such as industry, offshore);
  the vegetation metrics keep type 0 only.

## Tables (views.sql)

| Table | Rows | What |
|---|---|---|
| `fact_detection` | 59,568 | one row per detection: `acq_date` (UTC), `acq_time` (HHMM UTC), `source` (product), `satellite`, `country`, `latitude`, `longitude`, `frp` (MW), `confidence` (as published), `confidence_band`, `day_night`, `type_code`, `brightness` (kelvin) |
| `date` | 731 | every day from 1 Jan 2024 to 31 Dec 2025, with year, quarter, month and labels such as `2025 Q3` and `2025-08` |
| `source` | 3 | VIIRS NOAA-20, VIIRS S-NPP, MODIS, with instrument and pixel size |
| `satellite` | 4 | N20 (NOAA-20), N (Suomi NPP), Terra, Aqua, and the product each belongs to |
| `country` | 1 | Portugal |
| `confidence_band` | 3 | Low, Nominal, High: VIIRS l/n/h; MODIS under 30, 30 to 79, 80 and over |
| `day_night` | 2 | Day, Night (the satellite's flag, not local time) |
| `hotspot_type` | 4 | 0 vegetation fire, 1 active volcano, 2 other static land source, 3 offshore |

`fact_detection` joins to every other table on the column of the same name (`acq_date` to `date.date`).

## Metrics (nasa-firms.osi.yaml)

The original model's rule "one product at a time" is written into the metrics this way: a metric is blank whenever the
rows it is computed over hold more than one product. So group or filter by `source` to get a number.

| Metric | SQL |
|---|---|
| `detections` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN NULLIF(COUNT(*), 0) END` |
| `detections_in_source` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN NULLIF(COUNT(*), 0) END` |
| `vegetation_detections` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN NULLIF(COUNT(*) FILTER (WHERE fact_detection.type_code = '0'), 0) END` |
| `high_confidence_detections` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN NULLIF(COUNT(*) FILTER (WHERE fact_detection.confidence_band = 'High'), 0) END` |
| `high_confidence_share` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN COUNT(*) FILTER (WHERE fact_detection.confidence_band = 'High') * 1.0 / NULLIF(COUNT(*), 0) END` |
| `day_share` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN COUNT(*) FILTER (WHERE fact_detection.day_night = 'Day') * 1.0 / NULLIF(COUNT(*), 0) END` |
| `satellites_in_scope` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN NULLIF(COUNT(DISTINCT fact_detection.satellite), 0) END` |
| `total_frp` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN SUM(fact_detection.frp) END` |
| `average_frp` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN SUM(fact_detection.frp) / NULLIF(COUNT(*), 0) END` |
| `vegetation_frp` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN SUM(fact_detection.frp) FILTER (WHERE fact_detection.type_code = '0') END` |
| `static_land_detections` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN NULLIF(COUNT(*) FILTER (WHERE fact_detection.type_code = '2'), 0) END` |
| `low_confidence_detections` | `CASE WHEN COUNT(DISTINCT fact_detection.source) = 1 THEN NULLIF(COUNT(*) FILTER (WHERE fact_detection.confidence_band = 'Low'), 0) END` |
| `all_product_rows` | `NULLIF(COUNT(*), 0)` |

## What OSI can't express here

- **The default product.** The original model counts VIIRS NOAA-20 when no product is picked. An OSI metric cannot see
  what the query has filtered, so here the detection and FRP metrics are blank instead until you pick a product.
- **Picking satellites as products.** In the original, choosing Terra and Aqua counts as choosing MODIS, and NOAA-20
  plus Terra counts as two products (blank). Here the check is on the rows' own `source`, which gives the same result
  for those choices, but it cannot tell an empty selection from no selection.
- **Last acquisition date** (latest date in the whole model, whatever the filters): left out; a metric cannot ignore
  the query's filters.
- **Detections year to date, Detections prior year, Detections YoY %, FRP prior year, FRP YoY %:** left out. They move
  the date filter (same period a year earlier, start of year), which an OSI metric cannot do. Ask for both years and
  compare them in the query instead.
- **Peak day and Peak day detections** (the date with the most detections): left out; a ranking over days is not one
  aggregate.
- **Citation and Disclaimer:** text, not numbers; they are in this README and the data licence below.

## Data licence

NASA Earth science data, open with no restriction on reuse
([NASA data use guidance](https://www.earthdata.nasa.gov/engage/open-data-services-software-policies/data-use-guidance)).
NASA asks for this citation on anything built from FIRMS data:

> We acknowledge the use of data and/or imagery from NASA's Fire Information for Resource Management System (FIRMS)
> (https://www.earthdata.nasa.gov/firms), part of NASA's Earth Science Data and Information System (ESDIS).
> Data: NASA LANCE FIRMS country yearly active-fire CSVs (MODIS C6.1, VIIRS S-NPP, VIIRS NOAA-20).

And its disclaimer: the LANCE system is operated by the NASA/GSFC Earth Science Data and Information System (ESDIS).
The information presented through LANCE, Rapid Response, GIBS, Worldview, and FIRMS are provided "as is" and users bear
all responsibility and liability for their use of data. Full disclaimer: https://www.earthdata.nasa.gov/data/tools/firms
