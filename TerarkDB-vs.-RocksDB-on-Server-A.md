# TerarkDB vs. RocksDB on Server A

## 1. Hardware
|                                                                    | Server A                                  |
|--------------------------------------------------------------------|-------------------------------------------|
| CPU Number                                                         | 2                                         |
| CPU Type                                                           | Xeon E5-2680 v3                           |
| CPU Freq.                                                          | 2.5 GHz                                   |
| CPU Actual Freq.                                                   | 2.5 GHz                                   |
| Cores per CPU                                                      | 8 cores with 16 threads                   |
| Cores in total                                                     | 16 cores 32 threads                       |
| CPU Cache                                                          | 30M                                       |
| [CPU bogomips](http://www.cnblogs.com/youngerchina/p/5624439.html) | 4988                                      |
| Memory                                                             | 64GB                                      |
| Memory Freq.                                                       | DDR4 2133Hz                               |
| SSD Capacity                                                       | 2TB x 1                                   |
| SSD IOPS                                                           | 20000 <br/>(Network virtual SSD, not local SSD) |

## 2. DB Parameters
