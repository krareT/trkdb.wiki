# 目录
- 1 前言
- 2 测试方式
  - 2.1 硬件配置
- 3 写性能
- 4 读性能
  - 4.1 数据远小于内存（内存 64 GB）
  - 4.2 数据远大于内存（内存 3 GB）
# 1 前言

# 2 测试方式
- 测试工具
  - [Terark DB BenchmarkTest (https://github.com/Terark/terarkdb-tests)](https://github.com/Terark/terarkdb-tests)
- 测试数据
  - 由于YCSB的数据都是纯随机字符串生成的，离用户的真实场景相差较大，我们采用了[Amazon movie data (~ 8 million reviews)](https://snap.stanford.edu/data/web-Movies.html)数据进行测试
- 测试数据集尺寸
  - 约为 9.1 GB
  - 约 800 万条数据
  - 平均每条数据大约 1 KB
- 测试使用的引擎
  - MongoDB 默认存储引擎 Wiredtiger
  - Facebook 的 [RocksDB](https://github.com/facebook/rocksdb)
  - Terark 的 [TerarkDB](https://github.com/Terark/terarkdb)
- 读性能测试均是均匀分布与齐普夫（Zipf）分布测试
- 这里测量了读 95/99 分位延迟数据
## 2.1 硬件配置
- Intel(R) Core(TM) i7-6700K CPU @ 4.00GHz
- Kingston 16G @ 2133 MHz x4 (64G Total)
- SanDisk SD8SBAT256G1122 (256G SSD)
- Ubuntu 16.04.2 LTS
# 3 写性能

# 4 读性能
我们在开始读性能测试之前，首先批量的将所有数据写入数据库，然后重启服务器后开始测试。需要注意的是，除了数据远小于内存，其它的的读测试均是均匀分布与齐普夫分布测试。
- 内存受限情况，我们使用虚拟机达成
- RocksDB 使用 use_universal_compaction 选项
- WiredTiger 关闭 use_lsm 选项
- TerarkDB 使用默认配置选项
## 4.1 数据远小于内存（内存 64GB）
- 以下为数据压缩后大小与内存占用：
- 由于压缩后数据库的尺寸（Storage Size）与读测试的内存限制无关，后面不再重复该图表

![Data Storage Size (GB)](images/amazon_movies_parser/Data_Storage_Size(GB).png)

![Read Memory Usage (GB)](images/amazon_movies_parser/Read_Memory_Usage(GB).png)

- 后续所有测试都使用同一份数据

![Read (QPS) Unlimited Memory](images/amazon_movies_parser/Read(QPS)_Unlimited_Memory.png)

## 4.2 数据远大于内存（内存 3GB）
- 此种情况下所有存储引擎都达不到需要的内存
- TerarkDB 需要的内存只有 2.84G，略小于内存，不影响性能

![Read (QPS) Limited Memory](images/amazon_movies_parser/Read(QPS)_Limited_Memory.png)



