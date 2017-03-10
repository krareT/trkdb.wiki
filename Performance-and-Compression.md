# Performance and Compression
We have made a lot of benchmarks, here are some of them.

## Compression
| Original Data Size | Record Size | TerarkDB Compressed Size | RocksDB Compressed Size |
|--------------------|-------------|--------------------------|-------------------------|
| 40 GB              | 128 bytes   | 8.1 GB                   | 19 GB                   |
| 104 GB             | 512 bytes   | 12 GB                    | 40 GB                   |
| 415 GB             | 512 bytes   | 34 GB                    | 170 GB                  |
| 128 GB             | 2048 bytes  | 4.4 GB                   | 35 GB                   |



## OPS

![](images/random_read.png)


## Latency

