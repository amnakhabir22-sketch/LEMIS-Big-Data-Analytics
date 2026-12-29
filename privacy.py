"""Standalone export of privacy transformations in notebook cells 86, 89 and 98.
No credentials or salts are hard-coded. Displays masked fields only; a fresh
salt is generated when run. Does not overwrite original HDFS privacy evidence.
Syntax-checked; not rerun on the original VM.
"""
import argparse
from pyspark.sql import SparkSession, functions as F

parser = argparse.ArgumentParser()
parser.add_argument("--hdfs-root", default="hdfs://localhost:9000/user/hadoop/lemis")
args = parser.parse_args()
spark = (SparkSession.builder.appName("LEMIS_Privacy")
         .master("local[1]").config("spark.driver.memory", "512m")
         .config("spark.sql.shuffle.partitions", "4").getOrCreate())
enriched = spark.read.parquet(args.hdfs_root.rstrip("/") + "/enriched")

# Notebook cell 86
sensitive_cols = [
    c for c in enriched.columns
    if any(word in c.lower() for word in [
        "name", "address", "phone", "email",
        "permit", "control_number", "importer", "exporter"
    ])
]

print("Potentially sensitive columns:")
print(sensitive_cols)

print("All dataset columns:")
print(enriched.columns)

# Notebook cell 89
import secrets

salt = secrets.token_hex(32)

privacy_df = enriched.withColumn(
    "control_number",
    F.sha2(
        F.concat(F.lit(salt),
                 F.col("control_number").cast("string")),
        256
    )
).withColumn(
    "us_co", F.lit("MASKED")
).withColumn(
    "foreign_co", F.lit("MASKED")
).withColumn(
    "quantity_range",
    F.when(F.col("quantity") <= 0, "Invalid")
     .when(F.col("quantity") <= 10, "1-10")
     .when(F.col("quantity") <= 100, "11-100")
     .when(F.col("quantity") <= 1000, "101-1000")
     .otherwise("Above 1000")
)

privacy_df.select(
    "control_number",
    "us_co",
    "foreign_co",
    "quantity_range"
).show(5, truncate=False)

print("Protected records:", privacy_df.count())

# Notebook cell 98
print("BEFORE PRIVACY PROTECTION")

enriched.select(
    F.lit("Original identifier hidden").alias("control_number"),
    F.col("us_co").isNotNull().alias("us_company_present"),
    F.col("foreign_co").isNotNull().alias("foreign_company_present"),
    "quantity"
).show(5, truncate=False)

print("AFTER PRIVACY PROTECTION")

privacy_df.select(
    "control_number",
    "us_co",
    "foreign_co",
    "quantity_range"
).show(5, truncate=False)

spark.stop()
