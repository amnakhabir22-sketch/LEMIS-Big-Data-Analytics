# LEMIS — additional files for the existing repository
Amina Khabir · Roll 07

These files supplement the original notebook, dashboard, two sample CSV files and README already in the repository.
- `scripts/streaming.py` — standalone adaptation of executed notebook cells 74–82.
- `scripts/data_quality.py` — original quality rules and seeded corruption test, cells 84–85.
- `scripts/privacy.py` — original identifier hashing, company masking and quantity buckets (cells 86, 89, 98).
- `BigQuery_Queries.sql` — five original queries transcribed from screenshots and six teacher-amendment queries already prepared.
- `Data_Dictionary.pdf` — 30 fields.
- `evidence/` — 104 original image files; evidence_index.csv maps filenames, steps, captions and SHA-256.
- `LEMIS_HDFS_Listing_Archived.txt` — previously captured HDFS outputs, not a new recursive listing.

The Python exports have been syntax-checked. Run them in the existing Ubuntu/PySpark environment after Hadoop is started and the enriched HDFS Parquet data is available. Standalone streaming uses a fresh replay directory to avoid overwriting the previously demonstrated files.
Run from Ubuntu:
```bash
python scripts/data_quality.py
python scripts/streaming.py
python scripts/privacy.py
```

The original notebook and its genuine saved execution outputs remain the primary execution record. Keep the private repository and existing Git history intact.
