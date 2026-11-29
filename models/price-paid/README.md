# Price Paid (house sales in England and Wales)

What homes sold for in England and Wales, from HM Land Registry's Price Paid Data. The data is **one monthly update
file**: the records Land Registry added, changed or deleted in one month's publication (here the update published
27 Nov 2026: 95,542 records, sales dated 16 Jan 1995 to 30 Oct 2026, most of them September and October 2026). It is
not every sale that completed in a month: sales are registered weeks or months after they complete, so the newest
months are still filling in and older months hold only late arrivals.

No address is in the data (no postcode, house number or name, street or locality). Town, district and county are the
only geography.

## Tables

| Table | One row per | What |
|---|---|---|
| `fact_sale` | transaction id | the sale: transfer date, price in pounds, property type, tenure, new build or not, category, record status, location |
| `location` | town within a district | town, district, county (upper case, as Land Registry publishes them); a district sits in one county |
| `date` | day, 1995-01-01 to 2026-12-31 | year, quarter, month, `year_month` (`2026-09`) |
| `property_type` | type | D Detached, S Semi-detached, T Terraced, F Flat or maisonette, O Other |
| `duration` | tenure | F Freehold, L Leasehold, U Unknown |
| `build` | | New build or Established |
| `category` | | Standard (A): a sale for value of one home. Additional (B): repossessions, buy-to-lets bought with a mortgage, sales to companies, property typed Other |
| `record_status` | | Added, Changed or Deleted |

`fact_sale.is_standard_sale` is true for a category A record that is not deleted. **That is what a "sale" means in
every price and sales figure.** A deleted record withdraws an earlier one and is never a sale; a changed record counts.
Join `fact_sale.location_key` to `location`, `fact_sale.transfer_date` to `date.date`, and the code columns to their
tables. (The original model's calendar ran to the end of the current year at refresh; here it is fixed at 2026-12-31.)

## Metrics

Every one counts or prices standard sales unless it says otherwise.

| Metric | SQL |
|---|---|
| sales | `COUNT(*) FILTER (WHERE fact_sale.is_standard_sale)` |
| all_records | `COUNT(*)` (every record: standard and additional, added, changed and deleted) |
| deleted_records | `COUNT(*) FILTER (WHERE fact_sale.record_status = 'Deleted')` |
| additional_transfers | `COUNT(*) FILTER (WHERE fact_sale.category = 'Additional' AND fact_sale.record_status <> 'Deleted')` |
| median_price | `MEDIAN(fact_sale.price_gbp) FILTER (WHERE fact_sale.is_standard_sale)` (with an even count, the mean of the two middle prices) |
| mean_price | `AVG(fact_sale.price_gbp) FILTER (WHERE fact_sale.is_standard_sale)` |
| total_consideration | `SUM(fact_sale.price_gbp) FILTER (WHERE fact_sale.is_standard_sale)` |
| lowest_price | `MIN(fact_sale.price_gbp) FILTER (WHERE fact_sale.is_standard_sale)` |
| highest_price | `MAX(fact_sale.price_gbp) FILTER (WHERE fact_sale.is_standard_sale)` |
| freehold_share | `COUNT(*) FILTER (WHERE fact_sale.is_standard_sale AND fact_sale.duration_code = 'F') * 1.0 / NULLIF(COUNT(*) FILTER (WHERE fact_sale.is_standard_sale), 0)` |
| new_build_sales | `COUNT(*) FILTER (WHERE fact_sale.is_standard_sale AND fact_sale.build = 'New build')` |
| sales_under_250000 | `COUNT(*) FILTER (WHERE fact_sale.is_standard_sale AND fact_sale.price_gbp < 250000)` |
| sales_1_million_or_more | `COUNT(*) FILTER (WHERE fact_sale.is_standard_sale AND fact_sale.price_gbp >= 1000000)` |

## What OSI can't express here

These measures of the original model are left out of the OSI file, because a metric in OSI is one aggregate over the
rows in front of it and cannot step outside them:

- **Share of sales** and **Share of consideration**: a group's sales (or money) over the sales in the same dates
  across every location, property type, tenure and build. The denominator throws away some of the filters the
  question applied and keeps others (dates, category, status). Compute it in the query: the group's count over the
  total for the same month, e.g. with `sum(count(*)) OVER ()`. Watch which total: "Kent's share" is over Kent, not over
  all of England and Wales.
- **Sales prior month** and **Median price prior month**: the same figure for the month before. Compute it by
  running the metric for the earlier month and joining on the grouping.
- **Median price change**: this month's median minus last month's, blank unless both months have standard sales.
  Built from the two above.
- **Attribution**: a text measure carrying the licence line with the year of the latest sale. Not a number; the
  licence line is below.

## Data and licence

HM Land Registry Price Paid Data, mirrored on Hugging Face at
[jonsandmann/price-paid](https://huggingface.co/datasets/jonsandmann/price-paid) (file `data/price_paid_monthly.parquet`,
pinned in `data/sources/price-paid.json`). The file keeps Land Registry's column positions (`Column1` id, `Column2`
price, `Column3` transfer date, `Column5` property type, `Column6` new build flag, `Column7` tenure, `Column12` town,
`Column13` district, `Column14` county, `Column15` category, `Column16` record status).

Contains HM Land Registry data © Crown copyright and database right 2026. This data is licensed under the
[Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
