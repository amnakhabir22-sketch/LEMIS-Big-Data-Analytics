# LEMIS trade routes and species priorities

Amina Khabir, Roll 07 • BigQuery export from 30 December 2026

## Which table to use

- **Selected_Routes.csv** gives one row per species code, country of origin and purpose. All 1,850 keys are unique. The three numbered groups of quantity columns hold separate units on the same route. Read each group with its own unit.
- **Route_Quantities.csv** lists the same routes by unit, with 1,897 rows. Use it to filter by unit. Of 1,850 routes, 1,805 have one unit, 43 have two and two have three.
- **Top_20_Species_Codes.csv** contains the original scores, exact factor ranks in the reasons and the five indicators. Five codes refer to broad groups. NONF and NONI share a name and must stay separate.
- **job_lBecL2GAyD0js2DaKyaURLb-sLj3.csv** is the untouched BigQuery download. Its 1,917 rows combine 20 ranked codes with 1,897 route and unit pairs. Route totals repeat across units. Use the first table above to count routes. Do not add quantities in different units or assume all route totals represent different shipments.

## Comparison rules

The SQL in the parent directory is LEMIS_Teacher_Changes.sql. Earlier exploratory queries are separate. Each route uses its three recorded codes as its key. A control number counts once within a year and group. Baseline shipment counts, reported USD and positive quantities use the 2011 and 2012 annual average. The baseline refusal rate pools all records in those two years. A change in refusal rate uses percentage points.

New routes had no baseline shipments. Fast-growing routes had a positive baseline, at least ten shipments in 2013 and at least 25% growth. These selection rules give 1,733 new routes and 117 fast-growing routes. A new observation is relative to this sample. Among the new routes, 1,505 occur with only one 2013 shipment. Among fast-growing routes, reported value rose on 70 and fell on 47. Refusal rates rose on five, fell on ten and held steady on 102.

The ranking compares 248 eligible species codes. It requires a positive baseline, at least ten 2013 shipments and a reported 2013 value. Each of shipment count, reported USD, record-level refusal rate, shipment growth and origin-code count contributes up to 20 points using its cumulative distribution. The score breaks ties by code. Each reason shows two high-ranking indicators. This is a review list for a historical sample. A high score alone says nothing conclusive about legality.

## Interpreting gaps

A new route has no baseline refusal rate or meaningful percentage growth. The query preserves missing USD values on 728 routes and undefined quantity changes on nine unit rows. It assigns zero to a unit with no records for that period. Records without a positive amount give a blank quantity. Blank columns can also indicate a field that does not apply to the row type. A numeric zero is different from a blank. The analysis keeps source categories such as Unknown and origin code XX. Counts of origin codes may differ from counts of known countries.

## Reproducing the checks

Run `python3 verify_export.py` from this directory with the supplied original download. It uses only the Python standard library and rebuilds the three derived CSVs. It checks unique keys and unit rows, consistent route totals, shipment growth and changes, differences in quantity, USD and refusal rates, and the ordering and indicators in the 20 reasons. These checks use only the exported rows. Recomputing the scores against all eligible codes requires the original BigQuery table.

See report pages 5 and 11–13 and digital logbook pages 136–137.
