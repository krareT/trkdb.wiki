## 背景
我们知道，KeyValue 数据库，就是通过搜索 Key 得到 Value 的数据库，所以 Key 需要索引，Value 不需要索引，并且，在绝大多数情况下，Key 的长度比 Value 的长度小得多。

TerarkDB 有两个核心概念：CO-Index 和 PA-Zip
* **CO-Index**: 即 **C**ompressed **O**rdered **Index**，把一个类型为 `ByteArray` 的 Key，映射到一个整数 ID，这个 ID 用来访问 PA-Zip 中相应的那条 Value。
* **PA-Zip**: **P**oint **A**ccessible **Zip**，可以看做是一个抽象的 `array<ByteArray>`，核心功能是把 ID 作为抽象数组的下标，去访问该抽象数组的元素，这些元素都是压缩存储的。

Terark SST 由 CO-Index 和 PA-Zip 组成，创建 SST 的时候，实际上是创建 CO-Index 和 PA-Zip，Key 很短，Value 很长，为了兼顾性能和内存用量。创建 CO-Index 时，我们会把相应的 Key 都放在内存中，创建 PA-Zip 时，我们只把关键数据(例如字典)放入内存，这算是最简单的内存控制（暂且叫做**内存控制-1**）。

## 创建 Terark SST 需要对输入扫描两遍
创建 SST 的时候，RocksDB 会扫描输入序列，对每条数据调用 `SSTBuilder.Add(Key,Value)`，完成一个 SST 的构建时，调用 `SSTBuilder.Finish()`，以这样的方式，SSTBuilder 就只能对输入序列扫描一次。

如果要对输入做第二次扫描，就需要付出一些努力了。开始的时候，我们在第一次扫描的过程中，把拿到的数据保存到一个临时文件中，第二遍扫描直接读那个临时文件就可以了。实际上，第二遍扫描只是按第一遍扫描的顺序，把 value 读一遍，所以这个临时文件只需要保存 value。

## 内存控制-2
创建 CO-Index 和 PA-Zip 都需要大量内存，所以进一步的内存限制是必须的。

第一次扫描中，我们总是把 Key 写到临时文件中，到执行 Index 创建时，我们再把这个临时文件读进内存：
* 只有内存不会超限时，我们才会把 Key 文件读进内存，去创建 CO-Index
* 如果内存超限，CO-Index 的创建就必须排队等待

PA-Zip 也一样，如果内存超限(字典需要大量内存)，也必须排队等待。

排队策略也需要仔细设计：
* SST Flush 是把 MemTable 压缩成 SST，这些 SST 的尺寸很小，创建时需要的内存也小，但优先级最高
* Compaction 产生的 SST 一般都很大，创建时需要的内存也很大，优先级较低
* 按照小作业优先的原则，大 SST 应该降低优先级，但不能无限等待（大作业被饿死）

## 不需要临时文件的两遍扫描
通过临时文件的方式实现两遍扫描，需要不少磁盘空间，特别是对于我们，Terark SST 的尺寸都很大（尺寸越大，压缩率越高，多在 GB 级别），磁盘空间的需求就太多了。

在官方版 RocksDB 的框架内，实现两遍扫描没有别的办法，所以我们只有自己去魔改 RocksDB，魔改的过程充满了各种曲折……

最终，我们还是找到了办法：创建一个专用的 iterator 进行第二遍扫描，这个 iterator 实际上是 RocksDB 自身第一遍扫描用的那个 iterator 的深拷贝，所有相关的辅助对象，例如 `Merger`, `CompactionFilter`, `RangeDelAggregator` ... 都需要为第二遍扫描的 iterator 创建一个副本。

## iterator 太慢
貌似所有的问题都已经解决，我们只需要一点磁盘临时空间，和很小的内存，就可以创建出 Terark SST，各项指标非常优异：
* SST 文件尺寸非常小，比 RocksDB 原生的 SST 小得多，因为我们的压缩率很高
* SST 内存占用非常小，因为使用全局压缩算法，内存用量的上限就是 SST 文件尺寸
* SST 随机访问非常快，直接在压缩的数据上进行定点访问，省去了双缓存等不必要的开销

有一天，我们在 MyRocks 中碰到一个场景，好日子忽然到头了……

在 MyRocks 中，如果某个 table 有 *n* 个索引(包括主键索引)，对每一条 SQL 数据，在 RocksDB 存储层就有 *n* 条 KeyValue 数据，每个索引占一条，其中，辅助索引(Secondary Index)的 value 是空的。如果某个 table 有很多个辅助索引，就会产生很多条 value 为空的数据，这就是 Compaction 性能杀手，下面我们解释原因：

RocksDB Compact 相当于对多路(按Key)有序的输入序列进行归并，产生一个有序的输出序列，其中，可以把多路输入和归并算法封装起来，对外抽象成 `MergeIterator`，归并的过程相当慢，RocksDB 的归并算法用 Heap，但即使用 LoserTree，也快不到哪里去。这里的主要问题在于：

如果数据的总量(KeyValue 的总字节数)相同
* 当 value 很**长**的时候，KeyValue 的条目数就很**小**，整体的性能取决于 value 的解压速度，`MergeIterator` 慢一点无所谓
* 当 value 很**短**的时候，KeyValue 的条目数就很**大**，整体的性能取决于 `MergeIterator`
  * MyRocks 辅助索引的 value 甚至短到了 0，`MergeIterator` 就几乎完全决定了总体的性能

