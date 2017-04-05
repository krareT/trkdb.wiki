# 目录
- 1 前言
- 2 测试方式
  - 2.1 硬件配置
- 3 读性能
  - 3.1 数据远小于内存（内存 64 GB）
  - 3.2 数据远大于内存（内存 3 GB）
# 1 前言
我们将 TerarkDB 集成到了 MongoDB 社区版中，后续我们会逐步发布性能测试报告。
- TerarkDB 是我们替换了 RocksDB 的 SST (Static Sorted Table) 后的产品
- Mongo-Rocks 是 Facebook 官方适配 RocksDB 作为 MongoDB 存储引擎的产品
- Mongo-Terocks 指使用 TerarkDB 的 Mongo-Rocks
- MongoDB 版本为 r3.5.4
# 2 测试方式
- 测试工具
  - [Terark DB BenchmarkTest (https://github.com/Terark/terarkdb-tests)](https://github.com/Terark/terarkdb-tests)
- 测试数据
  - 我们采用了[Amazon movie data (~ 8 million reviews)](https://snap.stanford.edu/data/web-Movies.html)数据进行测试
- 测试数据集尺寸
  - 约为 9.1 GB
  - 约 800 万条数据
  - 平均每条数据大约 1 KB
- 测试使用的引擎
  - MongoDB 默认存储引擎 Wiredtiger
  - Facebook 的 [RocksDB](https://github.com/facebook/rocksdb)
  - Terark 的 [TerarkDB](https://github.com/Terark/terarkdb)
## 2.1 硬件配置
- Intel(R) Core(TM) i7-6700K CPU @ 4.00GHz
- Kingston 16G @ 2133 MHz x4 (64G Total)
- SanDisk SD8SBAT256G1122 (256G SSD)
- Ubuntu 16.04.2 LTS
# 3 读性能
我们在开始读性能测试之前，首先批量的将所有数据写入数据库，然后重启服务器后开始测试。
- 内存受限情况，我们使用虚拟机达成
- RocksDB 使用 use_universal_compaction 选项
- WiredTiger 关闭 use_lsm 选项
- TerarkDB 使用默认配置选项
## 3.1 数据远小于内存（内存 64GB）
- 以下为数据压缩后大小与内存占用：
- 由于压缩后数据库的尺寸（Storage Size）与读测试的内存限制无关，后面不再重复该图表
![Data Storage Size (GB)](images/amazon_movies_parser/Data_Storage_Size(GB).png)
![Unlimited Read Memory Usage (GB)](images/amazon_movies_parser/Unlimited_Read_Memory_Usage(GB).png)
![Read (QPS) Unlimited Memory](images/amazon_movies_parser/Read(QPS)_Unlimited_Memory.png)
## 3.2 数据远大于内存（内存 3GB）
- TerarkDB 需要的内存接近 3 GB，性能几乎不受影响
- RocksDB、Wiredtiger 被内存限制影响较大
![Limited Read Memory Usage (GB)](images/amazon_movies_parser/Limited_Read_Memory_Usage(GB).png)
![Read (QPS) Limited Memory](images/amazon_movies_parser/Read(QPS)_Limited_Memory.png)

