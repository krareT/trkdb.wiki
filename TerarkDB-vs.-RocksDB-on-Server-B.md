# TerarkDB vs. RocksDB on Server B

## 1. Test Dataset

We use the lineitem table in TPC-H dataset, and set the length of comment text field in the dbgen lineitem to 512 (from 27). So the average row length of the lineitem table is 615 bytes, in which, the key is the combination of the first 3 fields printed into decimal string from integers.

The total size of the dataset is `554,539,419,806 bytes`, with `897,617,396 lines`. The total size of the keys is `22,726,405,004 bytes`, the other part is values.

TPC-H dbgen generates raw data of strings, which we use directly in our test, without any transformation on the data.


## 2. Hardware
|                                                                    | Server B                                         |
|--------------------------------------------------------------------|--------------------------------------------------|
| CPU Number                                                         | 2                                                |
| CPU Type                                                           | Xeon E5-2630 v3                                  |
| CPU Freq.                                                          | 2.4 GHz                                          |
| CPU Actual Freq.                                                   | 2.6 GHz                                          |
| Cores per CPU                                                      | 8 cores with16 threads                           |
| Cores in total                                                     | 16 cores with 32 threads                         |
| CPU Cache                                                          | 20M                                              |
| [CPU bogomips](http://www.cnblogs.com/youngerchina/p/5624439.html) | 4793                                             |
| Memory                                                             | 64GB                                             |
| Memory Freq.                                                       | DDR4 1866Hz                                      |
| SSD Capacity                                                       | 480GB x 4                                        |
| SSD IOPS                                                           | Two Intel 730 IOPS 89000 <br/>Two Intel 530 IOPS 41000 |

## 3. DB Parameters

|                                      | RocksDB                                                                                                                                                                                                                  | TerarkDB                              |
|--------------------------------------|--------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|---------------------------------------|
| Level Layers                         | 4                                                                                                                                                                                                                        | 4                                     |
| Compression                          | Level 0 doesn’t compress<br/>Level 1~3 use Snappy                                                                                                                                                                        | All level uses<br/>Terark Compression |
| Compact Type                         | Level based compaction                                                                                                                                                                                                   | Universal compaction                  |
| MemTable Size                        | 1G                                                                                                                                                                                                                       | 1G                                    |
| Cache Size                           | 16G                                                                                                                                                                                                                      | Do not need                           |
| MemTable Number                      | 3                                                                                                                                                                                                                        | 3                                     |
| Write Ahead Log                      | Disabled                                                                                                                                                                                                                 | Disabled                              |
| Compact Threads                      | 2~4                                                                                                                                                                                                                      | 2~4                                   |
| Flush Threads <br/>(MemTable Compression) | 2                                                                                                                                                                                                                        | 2                                     |
| Terark Compress threads              | NA                                                                                                                                                                                                                       | 12                                    |
| Working Threads                      | 25 in total <br/>24 Random Read, 1 Write                                                                                                                                                                                     | Same as RocksDB                       |
| Target_file_size_base                | Default (64M)                                                                                                                                                                                                            | 1G                                    |
| Target_file_size_multiplier          | 1 (SST size in RocksDB<br/> do not influence performance)                                                                                                                                                                     | 5                                     |

For both of them, we disable all write speed limits:

- options.level0_slowdown_writes_trigger = 1000;
- options.level0_stop_writes_trigger = 1000;
- options.soft_pending_compaction_bytes_limit = 2ull<<40
- options.hard_pending_compaction_bytes_limit = 4ull<<40


## 4. Benchmark Charts
### 4.1. OPS Comparison
#### 4.1.1. TerarkDB OPS
![](images/terarkdb_vs_rocksdb_server_b/terarkdb_ops.png)
#### 3.1.2. RocksDB OPS
![](images/terarkdb_vs_rocksdb_server_b/rocksdb_ops.png)

### 4.2. DB Size Comparison
#### 4.2.1. TerarkDB DB Size
![](images/terarkdb_vs_rocksdb_server_b/terarkdb_dbsize.png)
#### 4.2.2. RocksDB DB Size
![](images/terarkdb_vs_rocksdb_server_b/rocksdb_dbsize.png)

### 4.3. Memory Usage Comparison
#### 4.3.1. TerarkDB Memory Usage
![](images/terarkdb_vs_rocksdb_server_b/terarkdb_memory.png)
#### 4.3.2. RocksDB Memory Usage
![](images/terarkdb_vs_rocksdb_server_b/rocksdb_memory.png)

### 4.4. CPU Usage Comparison
#### 4.4.1. TerarkDB CPU Usage
![](images/terarkdb_vs_rocksdb_server_b/terarkdb_cpu.png)
#### 4.4.2. RocksDB CPU Usage
![](images/terarkdb_vs_rocksdb_server_b/rocksdb_cpu.png)



## 5. Benchmark Detail Explanation

<table>
<tr>
<td width="20%">&nbsp;</td>
<td width="40%">RocksDB (DB Cache 16GB)</td>
<td width="40%">TerarkDB</td>
</tr>

<tr>
<td>0~2 minutes</td>
<td>Read OPS 970K <br/> Write OPS 100K (Apply Level Compaction)</td>
<td>Read OPS 1.92M <br/> Write OPS 120K (Sufficient memory)</td>
</tr>

<tr>
<td>2~15 minutes</td>
<td>Read OPS 620K <br/> Write OPS 96K</td>
<td>Read OPS 850K <br/> Write OPS 100K (Sufficient memory)</td>
</tr>

</table>
