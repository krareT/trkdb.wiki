# TerarkDB Tuning Guide

## SSTable size

SSTable size is contorled by 2 options:
- `ColumnFamilyOptions::target_file_size_base`
- `ColumnFamilyOptions::target_file_size_multiplier`

In most cases, TerarkDB default config works properly. But in some special case, it may be tuned:
- The `Key` is correlated to the data incoming time(mostly in time series DB)
- Data is added in time order

In these cases, smaller SSTable size is better, since the data may be deleted by delete a whole SSTable.
