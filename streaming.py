"""Standalone export of LEMIS_Part1_EDA.ipynb, cells 74–82.
Original streaming analysis: two historical batches, 30-day windows, memory sink,
CSV output. Shell commands are converted to subprocess calls. A fresh run
directory prevents overwriting the student's original streaming evidence.
Run from Ubuntu with the student's Hadoop/Spark environment active.
This exported script has been syntax-checked, not rerun on the original VM.
"""
import argparse
import subprocess
from datetime import datetime, timezone
from pyspark.sql import SparkSession, functions as F

parser = argparse.ArgumentParser()
parser.add_argument("--hdfs-root", default="hdfs://localhost:9000/user/hadoop/lemis")
parser.add_argument("--run-id", default=datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ"))
args = parser.parse_args()
root = args.hdfs_root.rstrip("/")
run = root + "/stream_replay_" + args.run_id

def hdfs(*args):
    subprocess.run(["hdfs", "dfs", *args], check=True)

spark = (SparkSession.builder.appName("LEMIS_Standalone_Streaming")
         .master("local[1]").config("spark.driver.memory", "512m")
         .config("spark.sql.shuffle.partitions", "4").getOrCreate())
enriched = spark.read.parquet(root + "/enriched")
hdfs("-mkdir", "-p", run + "/stream_input")


# Notebook cell 74
stream_data = enriched.select(
    "shipment_date",
    "country_name",
    "taxa",
    "quantity",
    "value",
    "action_label"
).filter(F.col("shipment_date").isNotNull())

stream_data.printSchema()
stream_data.show(5)

# Notebook cell 75
stream_data.filter(
    F.year("shipment_date") == 2011
).limit(1000).coalesce(1).write \
    .mode("overwrite") \
    .option("header", True) \
    .csv(run + "/stream_batch1")

stream_data.filter(
    F.year("shipment_date") == 2012
).limit(1000).coalesce(1).write \
    .mode("overwrite") \
    .option("header", True) \
    .csv(run + "/stream_batch2")

hdfs('-ls', run + '/stream_batch1')
hdfs('-ls', run + '/stream_batch2')

# Notebook cell 76
live_df = spark.readStream \
    .schema(stream_data.schema) \
    .option("header", True) \
    .option("maxFilesPerTrigger", 1) \
    .csv(run + "/stream_input")

print("Is streaming:", live_df.isStreaming)

live_df.printSchema()

# Notebook cell 77
stream_summary = live_df.withColumn(
    "event_time",
    F.col("shipment_date").cast("timestamp")
).groupBy(
    F.window("event_time", "30 days")
).agg(
    F.count("*").alias("total_records"),
    F.sum("value").alias("total_trade_value"),
    F.sum(
        F.when(F.col("action_label") == "Refused", 1)
        .otherwise(0)
    ).alias("refused_records")
)

stream_summary.printSchema()

# Notebook cell 78
query = stream_summary.writeStream \
    .outputMode("complete") \
    .format("memory") \
    .queryName("wildlife_stream") \
    .option("checkpointLocation",
            run + "/stream_checkpoint") \
    .start()

print("Streaming active:", query.isActive)

# Notebook cell 79
hdfs('-cp', run + '/stream_batch1/part-*.csv', run + '/stream_input/')

query.processAllAvailable()

spark.sql("""
SELECT * FROM wildlife_stream
ORDER BY window.start
""").show(20, truncate=False)

# Notebook cell 80
hdfs('-cp', run + '/stream_batch2/part-*.csv', run + '/stream_input/')

query.processAllAvailable()

spark.sql("""
SELECT * FROM wildlife_stream
ORDER BY window.start
""").show(30, truncate=False)

spark.sql("""
SELECT SUM(total_records) AS total_processed
FROM wildlife_stream
""").show()

# Notebook cell 81
final_stream = spark.sql("""
SELECT
    window.start AS window_start,
    window.end AS window_end,
    total_records,
    total_trade_value,
    refused_records
FROM wildlife_stream
ORDER BY window.start
""")

final_stream.coalesce(1).write \
    .mode("overwrite") \
    .option("header", True) \
    .csv(run + "/stream_output")

hdfs('-ls', run + '/stream_output')

# Notebook cell 82
query.stop()

print("Streaming active:", query.isActive)

spark.stop()
