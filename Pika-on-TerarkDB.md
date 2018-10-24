## Pika on TerarkDB

### Pika 简介

&emsp;&emsp;Pika 是一种支持持久化大容量存储的类 Redis 储存系统。除去解决了 Redis 无法应对大容量数据的问题, Pika 还可以提供支持全同步和部分同步的主从机制以提供更好的性能。

&emsp;&emsp;Pika 的架构图如下：

<img src=images/pika_on_terarkdb/pika_constructrue.png width="70%" height="70%" />

&emsp;&emsp;正如图中所示, Pika 使用 Blackwidow 桥接了一个轻薄的壳层Pika Process Layer 和 RocksDB 这一核心数据库, 通过 Blackwidow 将储存于 RocksDB 中的 key-value 对形式的数据封装成 Redis 格式的数据结构(Strings, Hash, List, Set, ZSet), 而壳层则是通过 Redis 协议与外界进行交互。

&emsp;&emsp;显然, 作为数据库核心的 RocksDB 是影响整个系统性能的最大因子。

### RocksDB

&emsp;&emsp;RocksDB 作为一种继承了 LevelDB 衣钵的 key-value 数据库, 使用了和 LevelDB 一样的 Log-Structured 结构用以储存数据, 同时允许高度灵活的配置使得其可以应对各种不同的应用场景与需求。我们不妨也看看 RocksDB 的架构设计 :

![](images/pika_on_terarkdb/rocksdb_constructure.png)

&emsp;&emsp;简要的解释一下图中表示的架构 : 对于 RocksDB 的每个 DBImpl 实例中都存在唯一的 Wal Log 和 Manifest, 供所有 ColumnFamily 共享。从内存的组织形式上来看, ColumnFamily 及其御下的所有 MemTable 和 Immutable Memtables 组成了数据的实质储存形式, 在调控逻辑的管控下与外界物理储存进行IO交互；从逻辑的组织形式上来看, VersionStorage 将物理储存中的 SST File 组织成 LSM Tree（Log Structured Merge Trees）的结构, 用以提升系统的读写性能。这两种组织形式通过 RocksDB 的内部组件进行整合, 使得其逻辑得以自洽, 从而将其组成一个逻辑完整可用的储存系统。

&emsp;&emsp;本质上, 所有的 ColumnFamily 是 VersionStorage 的中间件, 是 RocksDB 为了实现 LSM Tree 结构本身的一种具体实现方法, 虽然 LSM Tree 配合 block compression 较传统的 B-Tree 结构提高了不少的性能, 但它也有瑕疵。

### TerarkDB

&emsp;&emsp;TerarkDB 是我们修改版的 RocksDB, 包括了完全开源的 Terark RocksDB 和 部分依赖私有库的 Terark-Zip-RocksDB。 在与原版 API 一致的同时, TerarkDB 使用了自研的 Searchable Compression 技术, 这项技术借由 Succinct Data Structures 强大的信息压缩能力, 使得 TerarkDB 可以在接近信息论下界的空间内来表达具体的对象, 用以承载复杂的索引需求。

&emsp;&emsp;在使用这一系列特有技术实现了 RocksDB 的 MemTable 和 SSTable 的同时, TerarkDB 再对 key-value 进行特殊的压缩, 使得数据本身在达到极高压缩率的同时, 又可以为单条数据进行索引。并且这样还能带来一个好处, 保持数据以单条级别可索引的情况下, TerarkDB 能够在传统磁盘与固态硬盘上存储更多的数据 ( 比 snappy 算法多三倍以上 ), 在加载数据进入内存时显著地提高数据密度 ( 10倍以上 ), 从而大幅度地提升随机读性能。

&emsp;&emsp;这种单条索引的方式, 使得随机读写的性能大大增强, 且不会出现传统 block compression 在解压某个 block 中的单条或少数几条数据时被迫要解压整个 block, 而白白浪费了计算力和内存的情况。与之相反, 这种方式反而提高了内存的利用率, 在实际运行时, 内存中的数据密度提高, 导致需求的内存大大减少。基于上述的原因, 使用 TerarkDB 可以的达到如下的效果 :

&emsp;&emsp;**更高的随机读性能**

&emsp;&emsp;**更高的压缩率 (磁盘文件更小)**

&emsp;&emsp;**更低的内存使用 (对压缩文件使用 mmap, 没有双缓存问题)**

&emsp;&emsp;接下来我们不妨来看看 Pika 在 RocksDB 和 TerarkDB 上的真实运行状况。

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

#### 测试方法

&emsp;&emsp;由于 TerarkDB 可以在二进制层面兼容 RocksDB, 所以无需任何做修改, 只需要动态链接 TerarkDB 即可使用。但由于我们要测试的数据量非常大, 而 pika 默认使用的 config 的数据类型为 int, 并不能支持 2GB 以上的 block-cache-size。为了公平起见, 我们为 pika 修改了代码, 使其能够支持 2GB 以上的 block-cache-size。

&emsp;&emsp;同样由于数据过大的原因, pika 在 redis 的 pipeline 模式下会出现 buffer 过小的问题, 所以我们使用 redis 官方的 hiredis 编写了专门的测试程序, 可以准确地计算出真实的性能。

&emsp;&emsp;借由此, 我们测得了以下的数据。

#### 测试结果

当内存小于数据量, 即普通工况下：

![](images/pika_on_terarkdb/fig1.png)

当内存大于数据量的情况下：

<img src=images/pika_on_terarkdb/fig2.png width="50%" height="50%" />

### 结果解读

&emsp;&emsp;如上文的 Pika 简介中所述, Pika 上层的设计仅仅是轻薄的壳层, 极大限度上减少了内核与壳层交互过程中的中间开销, 使数据引擎更能发挥出本身的实力与素质, 在系统层面上发挥出更好的性能。

&emsp;&emsp;在内存有限, 数据量大于内存的情况下, 即平常的实际工况中, Pika on TerarkDB 的性能远高于原版；而在内存远大于数据量的情况, Pika on TerarkDB 的性能则稍低于原版。

&emsp;&emsp;出现这样情况的原因很简单, 在平常的实际工况中, TerarkDB 的独有技术可以有效提高内存与 IO 效能, 自然好于原版；而在内存可以肆意使用时, 原版可以将数据全部缓冲至内存, 自然会快一些。

&emsp;&emsp;原理纵然简单, 但这背后是 TerarkDB 为了追求极致性能而付出的深沉努力。包括了 Searchable Compression, CO-Index, Terark-sdsl, Nest Succinct Trie 等等这些核心的自研技术。结果正如测试结果表现出来的, TerarkDB 能够在实际工作场景中能够在节省资源与成本的同时, 表现出卓越的性能。