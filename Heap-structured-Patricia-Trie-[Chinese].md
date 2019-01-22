# Terark 怎样处理高压并发写入

众所周知，RocksDB 的写入流程继承自 LevelDB，其将多个写线程组成一个 Group，再决策出一个 Leader 负责 Group 的 WAL 及 Memtable 的提交，提交完后唤醒所有的 Follower，向上层返回结果。但之后， RocksDB 也不是仅仅止步于此，而是在写入时做了若干优化，主要包括 : 

1. 支持多线程同时写入，在多线程优化良好时比 Leader-Follower 结构要快很多。
2. 增加了 Merge Operator，优化了更新操作的效率。
3. 增加了列簇的概念，使得相关的 Key 可以储存在一起。

RocksDB 在执行写入时，直接以 Append 方式写到 Log 文件以及 Memtable，且不允许 Memtable 插入失败，因而十分快速。传统的 RocksDB 每一个 Column Family 分别有一组 Memtable 与 SST. 当某一个 Column Family 内存中的 memory table 超过阈值时，就转换成 Immute Memtable 并创建新的 Memtable，而这些 Immute Memtable 由一系列的 Memtable 组成，它们是只读的，可供查询，但不能更新数据。当 Immute Memtable 的数目超过设置的数值时，会触发 Flush，RocksDB 会调度后台线程将多个 Memtable 合并后再 Dump 到磁盘，生成一个新的 SST 文件。

在这整个过程中，Memtable 是承载数据的核心容器，而 RocksDB 提供的多种原生 Memtable 中最常用的就是 Skiplist Memtable. 顾名思义，其底层实现就是有序的 Skiplist. 所以本质上，对于 RocksDB 来说写过程其实是写 WAL 日志和数据插入 Skiplist 的过程. 纵然 Skiplist 结构本身对于多线程较为友好，但由于具体实现的限制，Skiplist 对于高压写的实际结果并非想象中的那么友好。

我们不妨来看看多线程下，Skiplist 写入不同大小数据时的情况：

|Data Size|Threads|Time (s)|Throughput (MB/s)|
|-|-|-:|-:|
|320 MB| 6 |  30.12 | 10.63 |
|640 MB| 6 |  72.88 |  8.78 |
|960 MB| 6 | 120.19 |  7.99 |
|320 MB| 4 |  47.70 |  6.71 |
|640 MB| 4 | 108.46 |  5.90 |
|960 MB| 4 | 173.23 |  5.54 |

究其原因，是 Insert 过程中，Skiplist 需要调用 O(lg(n)) 次比较器，其比较器本身的开销就已经不小，更不要提在每次插入操作时都要调用 O(lg(n)) 次的比较器所带来的总消耗。 

对于 TerarkDB 这样的高性能数据引擎来说，这种巨大的插入开销简直是如鲠在喉，难以接受。对于同样的高压并发写任务，我们不妨看看 TerarkDB 是以什么样的速度完成的：

|Data Size|Threads|Time (s)|Throughput (MB/s)|
|-|-|-:|-:|
|320 MB| 6 | 7.34  | 43.61 |
|640 MB| 6 | 16.90 | 37.89 |
|960 MB| 6 | 26.69 | 35.98 |
|320 MB| 4 | 10.90 | 29.35 |
|640 MB| 4 | 24.65 | 25.97 |
|960 MB| 4 | 41.42 | 23.18 |

从上面的数据不难看出，TerarkDB 以 RocksDB 原版 4 倍以上的速度完成了同样的高压并发写入任务。

相信了解 TerarkDB 的朋友已经知晓，TerarkDB 的主要承载数据结构是 [Patricia Trie](此处换成链接)。而为了应对这样密集的高压写任务，只需要将 Patricia Trie 的组织方式进行一些调整，构建一种适合高并发写入的 Memtable 即可。

这种针对高压写特别优化的 Patricia Trie Memtable 的思路其实并不复杂。坦白讲，这是一种常见的朴实的优化方法，即是将任务拆分成多个小尺度的子任务，使它们可以并行执行，且在并行执行中精巧地处理冲突，尽一切可能减少锁的数量，缩小锁的粒度。

Memtable 的结构如下图所示：

![](images/ptrie_memtable/fig_struct.png)

使用复数个 Patricia Trie 组成的集合来分别承载不同写线程的写入任务，这样的方法可以有效应对高压并行写入，结合上自动调节 Patricia Trie Set 所占用内存空间的大小，使得这一结构的时空性能都很优秀。而对于写入时的读请求，考虑到其占比较小，使用一个即时的堆状聚合器是再好不过的选择。这使得各类读操作可以在和 Skiplist 不相伯仲的时间内完成：

|Memtable Type|Operation|Time (µs)|Throughput (MB/s)|
|-|-|-:|-:|
|Patricia Trie|Get|7.136|53.83|
|Skiplist|Get|7.847|48.95|
|Patricia Trie|Seek|9.184|41.82|
|Skiplist|Seek|8.547|44.94|

需要特别指出的是，在这里 Patricia Trie Memtable 的每一个读操作其实都是执行了线程数的次数。换言之，在算法层面上，上表中的数据应该再除以 6，才大约是算法本身执行一次消耗的时间。

当然这只是大略的比例，若要得出一个相对精确的结果，我们不妨设：

![](images/ptrie_memtable/eq_0.png)

对于本文中的情况，有，

![](images/ptrie_memtable/eq_1.png)

显然，

![](images/ptrie_memtable/eq_2.png)

由上面的数据，可以得出 Patricia Trie 的效率约是 Skiplist 的 7 倍。




Lorem Ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua. Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat. Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur. Excepteur sint occaecat cupidatat non proident, sunt in culpa qui officia deserunt mollit anim id est laborum.
