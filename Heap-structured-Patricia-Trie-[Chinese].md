# Heap-structured Patricia Trie MemTable

Rocksdb 的写入流程继承自 Leveldb，由多个写线程组成一个 group， 再决策出一个 leader 负责 group 的 Wal-log 及 memtable 的提交，提交完后唤醒所有的 follower，向上层返回结果。而后 Rocksdb 也在写入时做了若干优化, 主要包括 : 
1. 支持多线程同时 Compaction，在多线程优化良好时可以比 leader-follower结构要快很多。
2. 增加了merge operator, 也就是原地更新, 优化了更新操作的效率。
3. 增加了列簇的概念，使得相关的 key 可以储存在一起。
4. 将 flush 与 compaction 分开由不同的线程池调度, 并使 flush 的优先级高于 compaction, 防止 stall.

Rocksdb 在执行写入时, 直接以 append 方式写到 log 文件以及 memtable, 且不允许 memtable 插入失败, 因而十分快速。传统的 Rocksdb 每一个 column family 分别有一个 memtable 与 sst. 当某一coloumn family 内存中的 memory table 超过阈值时，就转换成 immute memtable 并创建新的memtable，而这些 immute memtable 由一系列的 memtable 组成，它们是只读的，可供查询，但不能更新数据。当 immute memtable 的数目超过设置的数值时，会触发flush，Rocksdb 会调度后台线程将多个memtable 合并后再 dump 到磁盘, 生成一个新的 sst 文件。

在这整个过程中 memtable 是承载数据的核心容器, 而 rocksdb 提供的多种原生 memtable 中最常用的就是 skiplist memtable. 顾名思义, 其底层实现就是有序的 skiplist. 所以本质上, 对于 rocksbd 来说写过程其实是写 WAL 日志和数据插入 skiplist 的过程. 纵然 skiplist 结构本身对于多线程较为友好, 但由于具体实现的限制, skiplist 对于高压写的支持并非想象中的那么友好. 

我们不妨来看看多线程下, Skiplist 写入不同大小数据时的情况 :

|Data Size|Threads|Writing Time Cost|Writing Throughput|
|-|-|-:|-:|
|320 MB| 6 | 30.12 Sec. | 10.63 MB/Sec. |
|640 MB| 6 | 72.88 Sec. | 8.78 MB/Sec. |
|960 MB| 6 | 120.19 Sec. | 7.99 MB/Sec. |
|320 MB| 4 | 47.70 Sec. | 6.71 MB/Sec. |
|640 MB| 4 | 108.46 Sec. | 5.90 MB/Sec. |
|960 MB| 4 | 173.23 Sec. | 5.54 MB/Sec. |

究其原因, 是 Insert 过程中, skiplist 需要调用 log(n) 次比较器, 其比较器本身的开销就已经不小, 更不要提在每次插入操作时都要调用 log(n) 次的比较器所带来的总消耗。 

***自然地转场*


而对于 Patricia Trie......