-- Run as one GoogleSQL query in BigQuery. This only reads the LEMIS table.
-- Save the result as CSV. The first rows are species, followed by selected routes.
-- Use result_type to filter. For a route with multiple units, route totals repeat.
-- Filter unit_row = 1 before counting routes or adding route-level values.
-- Compare quantities only within a unit. Blank means the comparison is undefined.
-- A score is a review priority within this historical sample, not evidence of illegality.

WITH src AS (
  SELECT species_code,
         COALESCE(NULLIF(TRIM(CONCAT(genus, ' ', species)), ''), species_code) AS species_name,
         country_origin, purpose, shipment_year, control_number, action_label,
         value AS usd, quantity, NULLIF(TRIM(unit), '') AS unit
  FROM `bigquerylab-514604.lemis_data.wildlife_trade`
  WHERE shipment_year BETWEEN 2011 AND 2013 AND species_code IS NOT NULL
),
-- Count each shipment only once per year and group, even with several line items.
-- Species counts must be calculated independently, not by adding route counts.
two_levels AS (
  SELECT 'Species' AS result_type, CAST(NULL AS STRING) AS origin_key, CAST(NULL AS STRING) AS purpose_key, s.*
  FROM src AS s
  UNION ALL
  SELECT 'Route', country_origin, purpose, s.*
  FROM src AS s
  WHERE country_origin IS NOT NULL AND purpose IS NOT NULL
),
summary AS (
  SELECT result_type, species_code, MIN(species_name) AS species_name, origin_key, purpose_key,
         COUNT(DISTINCT CASE WHEN shipment_year = 2011 THEN control_number END) AS n11,
         COUNT(DISTINCT CASE WHEN shipment_year = 2012 THEN control_number END) AS n12,
         COUNT(DISTINCT CASE WHEN shipment_year = 2013 THEN control_number END) AS n13,
         COUNT(DISTINCT CASE WHEN shipment_year = 2013 THEN country_origin END) AS origins,
         COUNT(CASE WHEN shipment_year < 2013 THEN 1 END) AS old_rows,
         COUNT(CASE WHEN shipment_year = 2013 THEN 1 END) AS new_rows,
         SUM(CASE WHEN shipment_year < 2013 THEN usd END) AS old_usd,
         SUM(CASE WHEN shipment_year = 2013 THEN usd END) AS new_usd,
         COUNT(CASE WHEN shipment_year < 2013 AND action_label = 'Refused' THEN 1 END) AS old_refused,
         COUNT(CASE WHEN shipment_year = 2013 AND action_label = 'Refused' THEN 1 END) AS new_refused
  FROM two_levels
  GROUP BY result_type, species_code, origin_key, purpose_key
),
-- Use annual averages for counts and amounts. Refusal rates use records in each period.
periods AS (
  SELECT s.*, (n11+n12)/2.0 AS baseline,
         CASE WHEN old_rows = 0 THEN 0.0 ELSE old_usd/2.0 END AS baseline_usd,
         100.0 * old_refused / NULLIF(old_rows,0) AS old_rate,
         100.0 * new_refused / NULLIF(new_rows,0) AS new_rate
  FROM summary AS s
),
metrics AS (
  SELECT p.*, ROUND(100.0*(n13-baseline)/NULLIF(baseline,0),2) AS growth_pct
  FROM periods AS p
),
-- Change 1. Select the routes first, then match quantities on all three keys.
selected_routes AS (
  SELECT m.*, CASE WHEN baseline = 0 THEN 'New' ELSE 'Fast growing' END AS route_status,
         COUNT(*) OVER () AS selected_route_count
  FROM metrics AS m
  WHERE result_type = 'Route' AND n13 > 0
    AND (baseline = 0 OR (n13 >= 10 AND n13 >= 1.25 * baseline))
),
amounts AS (
  SELECT species_code, country_origin, purpose, unit,
         CASE WHEN COUNT(CASE WHEN shipment_year < 2013 THEN 1 END) = 0 THEN 0.0
              ELSE SUM(CASE WHEN shipment_year < 2013 AND quantity > 0 THEN quantity END)/2.0
         END AS baseline_qty,
         CASE WHEN COUNT(CASE WHEN shipment_year = 2013 THEN 1 END) = 0 THEN 0
              ELSE SUM(CASE WHEN shipment_year = 2013 AND quantity > 0 THEN quantity END)
         END AS qty_2013
  FROM src
  WHERE unit IS NOT NULL
  GROUP BY species_code, country_origin, purpose, unit
),
route_units AS (
  SELECT r.*, q.unit, q.baseline_qty, q.qty_2013,
         ROW_NUMBER() OVER (
           PARTITION BY r.species_code, r.origin_key, r.purpose_key ORDER BY q.unit
         ) AS unit_row
  FROM selected_routes AS r
  LEFT JOIN amounts AS q
    ON r.species_code = q.species_code
   AND r.origin_key = q.country_origin
   AND r.purpose_key = q.purpose
),
-- Change 2. Keep the existing five equal weights and the same eligibility rule.
eligible AS (
  SELECT m.*, COUNT(*) OVER () AS peers,
         ROUND(20.0 * (CUME_DIST() OVER (ORDER BY n13)
                     + CUME_DIST() OVER (ORDER BY new_usd)
                     + CUME_DIST() OVER (ORDER BY new_rate)
                     + CUME_DIST() OVER (ORDER BY growth_pct)
                     + CUME_DIST() OVER (ORDER BY origins)),2) AS score,
         RANK() OVER (ORDER BY n13 DESC) AS ship_rank,
         RANK() OVER (ORDER BY new_usd DESC) AS value_rank,
         RANK() OVER (ORDER BY new_rate DESC) AS refusal_rank,
         RANK() OVER (ORDER BY growth_pct DESC) AS growth_rank,
         RANK() OVER (ORDER BY origins DESC) AS origin_rank
  FROM metrics AS m
  WHERE result_type = 'Species' AND n13 >= 10 AND baseline > 0 AND new_usd IS NOT NULL
),
ranked AS (
  SELECT e.*, ROW_NUMBER() OVER (ORDER BY score DESC, species_code) AS priority_rank
  FROM eligible AS e
),
top_list AS (
  SELECT * FROM ranked WHERE priority_rank <= 20
),
-- Each species gets its two strongest eligible indicators, with actual values and ranks.
-- A zero refusal rate or non-positive growth is never cited as a source of concern.
factors AS (
  SELECT species_code, ship_rank AS pos, 1 AS tie_order,
         FORMAT('%d shipments (rank %d of %d)', n13, ship_rank, peers) AS detail FROM top_list
  UNION ALL
  SELECT species_code, value_rank, 2,
         FORMAT('USD %.2f reported value (rank %d of %d)', new_usd, value_rank, peers)
  FROM top_list WHERE new_usd > 0
  UNION ALL
  SELECT species_code, refusal_rank, 3,
         FORMAT('%.2f%% refusal rate (rank %d of %d)', new_rate, refusal_rank, peers)
  FROM top_list WHERE new_rate > 0
  UNION ALL
  SELECT species_code, growth_rank, 4,
         FORMAT('%.2f%% shipment growth (rank %d of %d)', growth_pct, growth_rank, peers)
  FROM top_list WHERE growth_pct > 0
  UNION ALL
  SELECT species_code, origin_rank, 5,
         FORMAT('%d recorded origin codes (rank %d of %d)', origins, origin_rank, peers)
  FROM top_list WHERE origins > 1
),
ordered_factors AS (
  SELECT f.*, ROW_NUMBER() OVER (PARTITION BY species_code ORDER BY pos, tie_order) AS seq
  FROM factors AS f
),
reasons AS (
  SELECT species_code, CONCAT('Review for ', MAX(CASE WHEN seq=1 THEN detail END),
         CASE WHEN COUNT(*) >= 2 THEN CONCAT(' and ', MAX(CASE WHEN seq=2 THEN detail END)) ELSE '' END, '.') AS reason
  FROM ordered_factors
  GROUP BY species_code
),
combined AS (
  SELECT t.result_type, t.priority_rank, t.species_code, t.species_name, t.score, e.reason,
         t.origins, t.origin_key, t.purpose_key, CAST(NULL AS STRING) AS route_status,
         t.baseline, t.n13, t.growth_pct, t.baseline_usd, t.new_usd, t.old_rate, t.new_rate,
         CAST(NULL AS STRING) AS unit, CAST(NULL AS FLOAT64) AS baseline_qty, CAST(NULL AS FLOAT64) AS qty_2013,
         NULL AS unit_row, NULL AS selected_route_count
  FROM top_list AS t
  JOIN reasons AS e ON t.species_code = e.species_code
  UNION ALL
  SELECT r.result_type, NULL, r.species_code, r.species_name, CAST(NULL AS FLOAT64), CAST(NULL AS STRING),
         NULL, r.origin_key, r.purpose_key, r.route_status,
         r.baseline, r.n13, r.growth_pct, r.baseline_usd, r.new_usd, r.old_rate, r.new_rate,
         r.unit, r.baseline_qty, r.qty_2013, r.unit_row, r.selected_route_count
  FROM route_units AS r
)
SELECT result_type, priority_rank, species_code, species_name, score AS priority_score,
       reason AS reason_for_attention, origins AS origin_countries_2013,
       origin_key AS country_origin, purpose_key AS purpose, route_status,
       baseline AS baseline_shipments, n13 AS shipments_2013, n13 - baseline AS shipment_change,
       growth_pct, unit, baseline_qty AS baseline_quantity, qty_2013 AS quantity_2013,
       qty_2013 - baseline_qty AS quantity_change,
       ROUND(baseline_usd,2) AS baseline_value_usd, ROUND(new_usd,2) AS value_2013_usd,
       ROUND(new_usd-baseline_usd,2) AS value_change_usd,
       ROUND(old_rate,4) AS baseline_refusal_pct, ROUND(new_rate,4) AS refusal_2013_pct,
       ROUND(new_rate-old_rate,4) AS refusal_change_pp, unit_row, selected_route_count
FROM combined
ORDER BY CASE WHEN result_type='Species' THEN 0 ELSE 1 END,
         priority_rank, shipments_2013 DESC, species_code, country_origin, purpose, unit_row;
