"""Standalone export of the LEMIS notebook data-quality checks (cells 84–85).
Loads the existing enriched Parquet dataset from HDFS; checks the original
eleven rules (including duplicates) and repeats the seeded-error test.
The corrupted sample is temporary and is not written to source data.
Syntax-checked; not rerun in the original Ubuntu VM.
"""
import argparse
from pyspark.sql import SparkSession, functions as F

parser = argparse.ArgumentParser()
parser.add_argument("--hdfs-root", default="hdfs://localhost:9000/user/hadoop/lemis")
args = parser.parse_args()
spark = (SparkSession.builder.appName("LEMIS_Data_Quality")
         .master("local[1]").config("spark.driver.memory", "512m")
         .config("spark.sql.shuffle.partitions", "4").getOrCreate())
enriched = spark.read.parquet(args.hdfs_root.rstrip("/") + "/enriched")

# Notebook cell 84
from pyspark.sql import functions as F

rules = {
    "Missing quantity": F.col("quantity").isNull(),
    "Missing value": F.col("value").isNull(),
    "Missing shipment date": F.col("shipment_date").isNull(),
    "Missing country": F.col("country_name").isNull(),
    "Missing taxa": F.col("taxa").isNull(),
    "Invalid quantity": F.col("quantity") <= 0,
    "Negative trade value": F.col("value") < 0,
    "Invalid action": ~F.col("action_label").isin("Cleared", "Refused"),
    "Date outside study period": ~F.col("shipment_year").between(2011, 2013),
    "Inconsistent year": F.year("shipment_date") != F.col("shipment_year")
}

results = []

for name, condition in rules.items():
    results.append((name, enriched.filter(condition).count()))

duplicates = enriched.count() - enriched.dropDuplicates().count()

results.append(("Duplicate records", duplicates))

quality_report = spark.createDataFrame(
    results, ["quality_rule", "violations"]
)

quality_report.show(20, truncate=False)

# Notebook cell 85
error_sample = enriched.filter(
    (F.col("quantity") > 0) &
    (F.col("value") >= 0)
).orderBy(F.rand(7)).limit(100).cache()

error_sample.count()

corrupted = error_sample \
    .withColumn("quantity", F.lit(-10)) \
    .withColumn("value", F.lit(-500.0)) \
    .withColumn("action_label", F.lit("Invalid")) \
    .withColumn("shipment_year", F.lit(1900))

print("Test records:", corrupted.count())

test_results = []

for name, condition in rules.items():
    test_results.append((
        name,
        error_sample.filter(condition).count(),
        corrupted.filter(condition).count()
    ))

spark.createDataFrame(
    test_results,
    ["quality_rule", "before_errors", "after_errors"]
).show(20, truncate=False)

error_sample.unpersist()
spark.stop()
