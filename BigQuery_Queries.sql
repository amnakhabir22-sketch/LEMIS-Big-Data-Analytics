-- LEMIS Big Data Analytics | Amina Khabir, roll no. 07
-- Part 3 queries transcribed from the original BigQuery screenshots, 24 December 2026.
-- Run each statement separately in Google BigQuery.

-- Screenshot step3-2_4.webp: total records.
SELECT COUNT(*) AS total_records
FROM `bigquerylab-514604.lemis_data.wildlife_trade`;

-- Screenshot step3-4_2.webp: annual summary.
SELECT shipment_year,
  COUNT(*) AS total_records,
  ROUND(SUM(value), 2) AS total_trade_value,
  ROUND(AVG(value), 2) AS average_value
FROM `bigquerylab-514604.lemis_data.wildlife_trade`
GROUP BY shipment_year
ORDER BY shipment_year;

-- Screenshot supplemental_bigquery_origin.webp: top 10 country names.
SELECT country_name,
  COUNT(*) AS total_records,
  ROUND(SUM(value), 2) AS total_trade_value
FROM `bigquerylab-514604.lemis_data.wildlife_trade`
GROUP BY country_name
ORDER BY total_records DESC
LIMIT 10;

-- Screenshot supplemental_bigquery_taxa.webp: wildlife categories.
SELECT taxa,
  COUNT(*) AS total_records,
  ROUND(SUM(value), 2) AS total_trade_value
FROM `bigquerylab-514604.lemis_data.wildlife_trade`
GROUP BY taxa
ORDER BY total_records DESC;

-- Screenshot step3-10_1.webp: clearance and refusal distribution.
SELECT action_label,
  COUNT(*) AS total_records,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS percentage
FROM `bigquerylab-514604.lemis_data.wildlife_trade`
GROUP BY action_label;

-- Teacher-requested additions, 29 December 2026.

-- LEMIS Big Data Analytics
-- Amina Khabir, Roll No. 07
-- BigQuery amendment queries run on 29 December 2026.
-- Execute each SELECT/WITH statement separately. The table is read-only here.
-- The 2011–2012 baseline is an annual average; record-level refusal is distinct
-- from shipment counting. ALL results are limited to the historical sample.
-- 1. Schema inspection: output 30 columns.
SELECT column_name, data_type
FROM `bigquerylab-514604.lemis_data.INFORMATION_SCHEMA.COLUMNS`
WHERE table_name = 'wildlife_trade';

-- 2. Outcome verification: 49,004 cleared, 873 refused records.
SELECT action_label, COUNT(*) AS total_records,
  COUNT(DISTINCT control_number) AS shipments
FROM `bigquerylab-514604.lemis_data.wildlife_trade`
GROUP BY action_label;

-- 3. Identify new and fast-growing routes: 1,850 rows.
WITH routes AS (
 SELECT species_code,
  ANY_VALUE(CONCAT(genus, ' ', species)) AS species_name,
  country_origin, purpose,
  COUNT(DISTINCT IF(shipment_year = 2011,control_number,NULL)) AS shipments_2011,
  COUNT(DISTINCT IF(shipment_year = 2012,control_number,NULL)) AS shipments_2012,
  COUNT(DISTINCT IF(shipment_year = 2013,control_number,NULL)) AS shipments_2013
 FROM `bigquerylab-514604.lemis_data.wildlife_trade`
 WHERE shipment_year BETWEEN 2011 AND 2013
 AND species_code IS NOT NULL AND country_origin IS NOT NULL AND purpose IS NOT NULL
 GROUP BY species_code,country_origin,purpose
), comparison AS (
 SELECT *, (shipments_2011+shipments_2012)/2.0 AS baseline,
 ROUND(100*SAFE_DIVIDE(shipments_2013-(shipments_2011+shipments_2012)/2.0,
 (shipments_2011+shipments_2012)/2.0),2) AS growth_pct
 FROM routes
)
SELECT *, CASE WHEN baseline=0 THEN 'New Route' ELSE 'Fast Growing' END AS route_status
FROM comparison
WHERE shipments_2013>0 AND (baseline=0 OR (growth_pct>=25 AND shipments_2013>=10))
ORDER BY shipments_2013 DESC;

-- 4. Compare value and refusal: 1,850 rows.
WITH routes AS (
 SELECT species_code,
 ANY_VALUE(CONCAT(genus,' ',species)) AS species_name,
 country_origin, purpose,
 (COUNT(DISTINCT IF(shipment_year=2011,control_number,NULL))+
  COUNT(DISTINCT IF(shipment_year=2012,control_number,NULL)))/2.0 AS baseline_shipments,
 COUNT(DISTINCT IF(shipment_year=2013,control_number,NULL)) AS shipments_2013,
 IF(COUNTIF(shipment_year<2013)=0,0,
 SUM(IF(shipment_year<2013,value,NULL))/2) AS baseline_value,
 SUM(IF(shipment_year=2013,value,NULL)) AS value_2013,
 100*SAFE_DIVIDE(COUNTIF(shipment_year<2013 AND action_label='Refused'),
 COUNTIF(shipment_year<2013)) AS baseline_refusal_rate,
 100*SAFE_DIVIDE(COUNTIF(shipment_year=2013 AND action_label='Refused'),
 COUNTIF(shipment_year=2013)) AS refusal_rate_2013
 FROM `bigquerylab-514604.lemis_data.wildlife_trade`
 WHERE shipment_year BETWEEN 2011 AND 2013
 AND species_code IS NOT NULL AND country_origin IS NOT NULL AND purpose IS NOT NULL
 GROUP BY species_code,country_origin,purpose
)
SELECT *,shipments_2013-baseline_shipments AS shipment_change,
 ROUND(value_2013-baseline_value,2) AS value_change,
 ROUND(refusal_rate_2013-baseline_refusal_rate,2) AS refusal_change_pp
FROM routes
WHERE shipments_2013>0
 AND (baseline_shipments=0 OR (shipments_2013>=10
 AND SAFE_DIVIDE(shipments_2013-baseline_shipments,baseline_shipments)>=0.25))
ORDER BY shipments_2013 DESC;

-- 5. Quantity by route and unit: 4,030 route-unit rows with 2013 activity.
-- Match this result to the selected routes using species_code, country_origin, purpose.
-- Exclude units with missing code and quantities that are not positive.
SELECT species_code,
 ANY_VALUE(CONCAT(genus,' ',species)) AS species_name,
 country_origin,purpose,unit,
 IF(COUNTIF(shipment_year<2013)=0,0,
 SUM(IF(shipment_year<2013 AND quantity>0,quantity,NULL))/2) AS baseline_quantity,
 SUM(IF(shipment_year=2013 AND quantity>0,quantity,NULL)) AS quantity_2013
FROM `bigquerylab-514604.lemis_data.wildlife_trade`
WHERE shipment_year BETWEEN 2011 AND 2013
 AND unit IS NOT NULL AND TRIM(unit)!=''
GROUP BY species_code,country_origin,purpose,unit
HAVING COUNTIF(shipment_year=2013)>0
ORDER BY quantity_2013 DESC;

-- 6. Species attention ranking: 20 rows.
-- Equal weight of 20 points for the 5 relative indicators. This is a
-- screening score, not a conservation risk or evidence of wrongdoing.
WITH species_stats AS (
 SELECT species_code, ANY_VALUE(CONCAT(genus,' ',species)) AS species_name,
 COUNT(DISTINCT IF(shipment_year=2013,control_number,NULL)) AS shipments,
 SUM(IF(shipment_year=2013,value,NULL)) AS total_value,
 100*SAFE_DIVIDE(COUNTIF(shipment_year=2013 AND action_label='Refused'),
 COUNTIF(shipment_year=2013)) AS refusal_rate,
 COUNT(DISTINCT IF(shipment_year=2013,country_origin,NULL)) AS origin_countries,
 (COUNT(DISTINCT IF(shipment_year=2011,control_number,NULL))
 +COUNT(DISTINCT IF(shipment_year=2012,control_number,NULL)))/2.0 AS baseline
 FROM `bigquerylab-514604.lemis_data.wildlife_trade`
 WHERE shipment_year BETWEEN 2011 AND 2013 AND species_code IS NOT NULL
 GROUP BY species_code
), metrics AS (
 SELECT *,ROUND(100*SAFE_DIVIDE(shipments-baseline,baseline),2) AS growth_pct
 FROM species_stats
 WHERE shipments>=10 AND baseline>0 AND total_value IS NOT NULL
), ranked AS (
 SELECT *,ROUND(20*(
 CUME_DIST() OVER(ORDER BY shipments)+
 CUME_DIST() OVER(ORDER BY total_value)+
 CUME_DIST() OVER(ORDER BY refusal_rate)+
 CUME_DIST() OVER(ORDER BY growth_pct)+
 CUME_DIST() OVER(ORDER BY origin_countries)),2) AS priority_score
 FROM metrics
)
SELECT *,ROW_NUMBER() OVER(ORDER BY priority_score DESC,species_code) AS priority_rank
FROM ranked
ORDER BY priority_rank
LIMIT 20;
