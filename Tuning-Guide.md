# TerarkDB Tuning Guide
There are some best practices you should know about TerarkDB, we will add those information ASAP, if you need help you can post a `issue` in this repository.

## 1.SSTable Size

SSTable size is controlled by 2 options:
- `ColumnFamilyOptions::target_file_size_base`
- `ColumnFamilyOptions::target_file_size_multiplier`

In most cases, You can keep TerarkDB's configuration as default, it will works fine. But if you meet the cases like these :
- Your record `key` is related to the insert time(mostly in time series DB).
- Your record `value` is ordered by time while inserting.

You may need to use a smaller SSTable size, since client users are likely to delete data that in the same SSTable, which will frequently causes whole SSTable deletions.

