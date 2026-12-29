# LEMIS – Global Wildlife Trade Analytics (2011–2013)

## Student Information
- Name: Amina Khabir
- Roll Number: 07
- Program: BS Data Science
- University: IMSciences, Peshawar
- Course: Big Data Analytics
- Project Type: Individual Project

## Project Overview
This project analyzes international wildlife trade records using the Law Enforcement Management Information System (LEMIS) dataset. The main objective is to understand wildlife trade patterns, shipment trends, countries of origin, wildlife categories, trade values, and shipment clearance and refusal rates.

## Dataset
- Dataset: LEMIS Wildlife Trade
- Time Period: 2011–2013
- Total Records: 49,877
- Origin Country Categories: 182
- Wildlife Categories: 15

## Technologies Used
- Apache Hadoop
- Hadoop Distributed File System (HDFS)
- Apache Spark and PySpark
- Spark SQL
- Spark MLlib
- Spark Structured Streaming
- Google BigQuery
- Microsoft Power BI
- Python
- Jupyter Notebook
- Ubuntu and Oracle VirtualBox
- Git and GitHub

## Project Implementation

### Part 1 – Data Preparation and EDA
Loaded wildlife trade data into HDFS, cleaned the dataset, handled missing values, performed exploratory data analysis, and created derived features.

### Part 2 – Spark SQL
Performed SQL queries, joins, aggregations, window functions, and country-level and category-level analysis.

### Part 3 – Text and Geographic Analysis
Analyzed wildlife-related textual attributes and geographical trade patterns.

### Part 4 – Google BigQuery
Uploaded the processed dataset to BigQuery and performed cloud-based analytical queries.

### Part 5 – Machine Learning
Implemented linear regression for trade value prediction and logistic regression and random forest for shipment refusal classification. Class imbalance was also investigated using weighted logistic regression.

### Part 6 – Streaming, Data Quality and Privacy
Implemented simulated streaming using Spark Structured Streaming, tested data quality rules through error injection, and applied privacy protection techniques.

### Part 7 – Power BI Dashboard
Developed an interactive dashboard containing:
- Six KPI cards
- Annual shipment trends
- Top 10 origin categories
- Wildlife category distribution
- Cleared versus refused shipments
- Interactive geographical map
- Year, country, and wildlife category slicers

## Key Findings

| Metric | Result |
|---|---:|
| Total Records | 49,877 |
| Total Reported Trade Value | Approximately 227 million |
| Cleared Records | 49,004 |
| Refused Records | 873 |
| Refusal Rate | 1.75% |
| Origin Country Categories | 182 |
| Records in 2011 | 16,173 |
| Records in 2012 | 17,085 |
| Records in 2013 | 16,619 |

Indonesia had the highest number of records, while mammals were the largest wildlife category. The highest annual record count was observed in 2012.

## Limitations
- Some records contain missing trade values.
- Shipment refusal classes are highly imbalanced.
- Regression performance indicates limited predictive reliability.
- Six geographical categories could not be mapped.
- Streaming was simulated using historical data.
- The dataset represents recorded LEMIS trade activity rather than all worldwide wildlife trade.

## Project Files
- LEMIS_Part1_EDA.ipynb – Main implementation notebook
- LEMIS_Wildlife_Trade_Dashboard.pbix – Interactive Power BI dashboard
- LEMIS CSV files – Source data

## Conclusion
This project demonstrates an end-to-end big data analytics workflow involving distributed storage, data processing, cloud analytics, machine learning, streaming, data quality, privacy protection, and interactive business intelligence visualization.
