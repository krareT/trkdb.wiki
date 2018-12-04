## Pika on TerarkDB

### Pika 简介

&emsp;&emsp;Pika 是一种支持持久化大容量存储的类 Redis 储存系统。解决了 Redis 无法应对大容量数据的问题，另外， Pika 还支持全同步和部分同步的主从机制，从而提供了更好的性能。

&emsp;&emsp;Pika 的架构图如下 _（摘自 Pika 官方）_：

<img src=images/pika_on_terarkdb/pika_constructrue.png width="70%" height="70%" />

&emsp;&emsp;正如图中所示, Pika 使用 Blackwidow 桥接了一个轻薄的壳层Pika Process Layer 和 RocksDB 这一核心数据库, 通过 Blackwidow 将储存于 RocksDB 中的 key-value 对形式的数据封装成 Redis 格式的数据结构(Strings, Hash, List, Set, ZSet), 而壳层则是通过 Redis 协议来与外界进行交互。

&emsp;&emsp;显然, 作为数据库核心的 RocksDB 是影响整个系统性能的最大因子。

<hr/>

### RocksDB 简介

&emsp;&emsp;RocksDB 作为一种继承了 LevelDB 衣钵的 key-value 数据库, 使用了和 LevelDB 一样的 Log-Structured 结构来储存数据, 同时允许高度灵活的配置使得其可以应对各种不同的应用场景与需求。我们不妨也看看 RocksDB 的架构设计 :

![](images/pika_on_terarkdb/rocksdb_constructure_color.png)

&emsp;&emsp;简要的解释一下图中表示的架构 : 对于 RocksDB 的每个 DBImpl 实例中都存在唯一的 Wal Log 和 Manifest, 供所有 ColumnFamily 共享。从内存的组织形式上来看, ColumnFamily 及其御下的所有 MemTable 和 Immutable Memtables 组成了数据的实质储存形式, 在调控逻辑的管控下与外界物理储存进行IO交互；从逻辑的组织形式上来看, VersionStorage 将物理储存中的 SST File 组织成 LSM Tree（Log Structured Merge Trees）的结构, 用以提升系统的读写性能。这两种组织形式通过 RocksDB 的内部组件进行整合, 使得其逻辑得以自洽, 从而将其组成一个逻辑完整可用的储存系统。

&emsp;&emsp;本质上, 所有的 ColumnFamily 是 VersionStorage 的中间件, 是 RocksDB 为了实现 LSM Tree 结构本身的一种具体实现方法, 虽然 LSM Tree 配合 block compression 较传统的 B-Tree 结构提高了不少的性能, 但它也有瑕疵。

<hr/>

### TerarkDB 简介

&emsp;&emsp;TerarkDB 是我们修改版的 RocksDB, 包括了完全开源的 Terark RocksDB 和 部分依赖私有库的 Terark-Zip-RocksDB。 在与 RocksDB API 一致的同时, TerarkDB 使用了自研的 Searchable Compression, 替代了 RocksDB 原有的数据压缩与索引技术。

&emsp;&emsp;Searchable Compression 是 Terark 独立研发的高性能数据引擎技术簇统称, 其核心意义在于直接在压缩的数据上执行搜索和访问, 具体而言 :

- 摒弃了传统块压缩方法, 使用全局压缩

&emsp;&emsp;_全局压缩的优势在于压缩率要远高于块压缩, 但与此同时带来的问题便是索引和解压的复杂性直线上升, 所幸的是接下来的两个核心技术解决了这个难题。_

- 对 Key 使用具有快速搜索能力的 Compressed Ordered Index
- 对 Value 使用具有定点访问能力的 Point Accessible Zip

&emsp;&emsp;_Compressed Ordered Index 和 Point Accessible Zip 是由多种不同的压缩技术和索引技术组成的综合性高压缩率全局索引。从常见的压缩算法, 基本索引结构, 到复杂的指令级 Succinct Data Structures, Recursive Patricia Tire 及其衍生结构等等, 这些精心设计算法与数据结构聚合成一种强大的数据引擎支撑组件, 可以承载不同情况下的复杂的高性能数据压缩与索引需求。_

&emsp;&emsp; 这些技术使得 TerarkDB 能够在拥有极高数据压缩率的同时, 还能以单条数据为级别对压缩数据进行索引。正是这种单条索引的方式, 使得随机读取的性能大大增强, 且不会出现传统块压缩方法在解压某个数据块中的单条或少数几条数据时被迫要解压整个数据块, 而白白浪费了计算力和内存的情况。与之相反, 在实际运行时, TerarkDB 内存中的数据密度显著提高, 致使需求的内存减少, 同时也得益于此, 变相减少了 IO 压力, 进一步提高了系统性能。

- 总结下来, TerarkDB 达到的效果 :

  - 更高的随机读性能 ( QPS 更高 )

  - 更高的数据压缩率 ( 磁盘文件更小 )

  - 更低的内存占用率 ( 对压缩文件使用 mmap, 没有双缓存问题 )

&emsp;&emsp;接下来我们不妨来看看 Pika 在 RocksDB 和 TerarkDB 上的真实运行测试。

<hr/>

### 性能测试

#### 测试平台

<table border="0">
<tr><th align="right">CPU</th><td align="left">Intel(R) Xeon(R) CPU E5-2630 v3 @ 2.40GHz x2 (共 16 核 32 线程)</td></tr>
<tr><th align="right">内存</th><td align="left">Samsumg 16G @ 1866 MHz x12 (共 192 GB)</td></tr>
<tr><th align="right">硬盘</th><td align="left">INTEL SSDSC2BP480G4 IOPS 89000 (480 GB SSD)</td></tr>
<tr><th align="right">操作系统</th><td align="left">CentOS Linux release 7.3.1611 (Core)</td></tr>
</table>

#### 测试数据

- 测试数据集详情

  - 测试数据集为英文版维基百科
  - 总大小约为 109 GB
  - 共有约 3850 万条数据
  - 平均每条数据约 2.8 KB

#### Pika 配置

Pika 参数 : 
- thread-num : 24
- write-buffer-size : 1024 MB
- block-cache-size : 可用内存的一半
- target-file-size-base : 64 MB
- 其余配置皆为官方默认配置

Terark 参数 :
- thread-num : 24
- write-buffer-size : 1024 MB
- target-file-size-base : 64 MB
- 开启 mmap
- 其余配置皆为官方默认配置

#### 测试方法

&emsp;&emsp;考虑到 redis-benchmark 并非是真实数据的随机访问, 所以我们选择了数据量较大的英文维基百科, 并使用 redis 官方的 hiredis 库编写了专门的测试程序来模拟出真实的随机访问, 通过上述的方法可以准确地计算出真实的性能。

&emsp;&emsp;由此, 我们测得了以下的数据。

<hr/>

#### 总体情况

数据落盘后与不限内存运行时的储存资源占用状况 :

<img src=images/pika_on_terarkdb/disk_memory.png width=83% height="" />

<hr/>

不限内存运行时，每 GB 内存对 QPS 的贡献量：

<img src=images/pika_on_terarkdb/qps_per_gb.png width=70% height="" />

<hr/>

#### SATA SSD 上的具体测试结果

<hr/>

在 SATA SSD 上, 不同可用内存下的平均 QPS :

<img src=images/pika_on_terarkdb/qps_on_sata.svg />

<hr/>

在 SATA SSD 上, 不同可用内存下的 CPU 占用情况 : 

<img src=images/pika_on_terarkdb/cpu_usage_on_sata.svg />

<hr/>

在 SATA SSD 上, 不同可用内存下的 CPU 对 QPS 的贡献 : 

<img src=images/pika_on_terarkdb/cpu_contribute_on_sata.svg />

<hr/>

#### NVME SSD 上的具体测试结果

在 NVME SSD 上, 不同可用内存下的平均 QPS :

<img src=images/pika_on_terarkdb/qps_on_nvme.svg />

<hr/>

在 NVME SSD 上, 不同可用内存下的 CPU 占用情况 : 

<img src=images/pika_on_terarkdb/cpu_usage_on_nvme.svg />

<hr/>

在 NVME SSD 上, 不同可用内存下的 CPU 对 QPS 的贡献 : 

<img src=images/pika_on_terarkdb/cpu_contribute_on_nvme.svg />

<hr/>

### 结果解读

&emsp;&emsp;如上文的 Pika 简介中所述, Pika 上层的设计仅仅是轻薄的壳层, 极大限度上减少了内核与壳层交互过程中的中间开销, 使数据引擎更能发挥出本身的实力与素质, 在系统层面上发挥出更好的性能。

&emsp;&emsp;在内存有限, 数据量大于内存容量的情况下, 即大部分的实际工况中, Pika on TerarkDB 的性能远高于原版，而当我们将 Block-Size 调为 16KB 后 (默认为 4KB), 这一差距体现的更加明显。同时我们注意到在 Block-Size 扩大为 16KB 之后，原版 Pika 在可用内存为 40GB 时存在一个诡异的 QPS 下降，我们推断这是由于 RocksDB 内部调度的原因，而非 Pika 本身的问题。

&emsp;&emsp;造成这种性能差距的原因其实很简单, 在大部分的实际工况中, TerarkDB 的独有技术可以有效提高内存与 IO 效能, 自然好于原版 Pika ；而在内存可以肆意使用时, 原版 Pika 可以将数据全部缓冲至内存, 平均 QPS 有了显著的提高。 但与 TerarkDB 相比， 仍旧是 TerarkDB 凭借独有的算法与技术得以略胜一筹。

&emsp;&emsp;而在资源占用上, TerarkDB 的优势十分明显。仅仅占用了原版 Pika 约五分之一的内存, 却能提供比原版 Pika 更高的 QPS, 而每 GB 内存所贡献的 QPS 更是原版的数倍。在实际工况中, 这种节省资源的同时还能提高效能的作用不言自明。

&emsp;&emsp;需要特别说明的是：在 SATA SSD 上, 内存小于 24 GB时,  <sup>QPS</sup>/<sub>CPU</sub> 出现峰值的现象, 是由于磁盘 IO 被占满的情况下, CPU 仅有少数核心重载，而 CPU 将这几个核心睿频到一个较高的频率造成的; 大于 24GB 之后的 <sup>QPS</sup>/<sub>CPU</sub> 是更符合普遍情况的测试结果。而在 NVME SSD 上, 测试结果保持了高度的一致性。

&emsp;&emsp;但即使是 Pika 这样轻薄的壳层, 也会有一些性能损失, 这使得 Terark 引擎并未发挥出完全的性能, 通过我们之前所做的测试得到的结果, 可以得知 Terark 引擎拥有着高达 1300000 QPS 的随机访问性能。 

&emsp;&emsp;重剑无锋，大巧不工。 TerarkDB 卓越的性能背后是 Terark 团队为了追求极致性能而付出的不懈努力, 是 Terark 研发团队对 Searchable Compression 这一核心技术簇的不断精研与打磨。而结果也恰如测试所表现出来的一样, TerarkDB 能够在实际工作场景中节省资源与成本的同时, 展现出卓越的性能。