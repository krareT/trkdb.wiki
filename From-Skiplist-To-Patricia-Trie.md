# RocksDB MemTable: 从 SkipList 到 Patricia Trie

众所周知，RocksDB 在执行写入时，将数据以 Append 方式写入 WAL(Write-Ahead-Log) 以及 MemTable，且不允许 MemTable 插入失败（这给我们实现新 MemTable 造成了很大的麻烦）。

RocksDB 在 MemTable 的内存用量超过阈值时，就把它转换成 Immutable MemTable 并创建新的 MemTable，顾名思义，Immutable MemTable 只可读取，不可写入。

---

## 写入性能

RocksDB 的 SkipList 使用了 LockFree 技术，多线程插入时基本可以达到 Linear Scale，性能十分出众。但是，在 Insert 过程中，SkipList 需要执行 _**O(log(n))**_ 次 KeyCompare，当 KeyValue 中的 Value 很小时（例如 MyRocks 中的 SecondaryIndex，其 Value 一般是空的，即长度为 0），SkipList 的性能就难以接受了。

为此，我们首先使用基于数组的红黑树来实现 MemTable，但效果一般，并且并发插入性能还不如 SkipList。最终，我们下定决心，花费巨大精力实现了一个 [Patricia Trie](Dynamic-Patricia-Trie)（后面简称 Patricia），作为 MemTable 的支撑结构。

Benchmark 过程中我们特意将 WAL 关闭，并且将 KeyValue 中的 Value 设为空，从而更能够体现出不同 MemTable 之间的性能差别。

先看写性能（Put 操作）：

![](images/ptrie_memtable/put.png)

从上面的数据不难看出，Patricia 的性能远超 SkipList，并且，随着线程数增加，两者性能的倍数也在增加！实际上，这个性能比较中还掺杂了 RocksDB 本身的开销，如果去除 RocksDB 本身的开销，两者的性能差距大约是 7.35 倍（详见文末的证明）。

---

## 结构解析

前面提到，我们使用 [Patricia Trie](https://github.com/Terark/terarkdb/wiki/Dynamic-Patricia-Trie) 作为 MemTable 的支撑结构。为了尽可能发挥 [Patricia Trie](https://github.com/Terark/terarkdb/wiki/Dynamic-Patricia-Trie) 的性能，我们使用了一些特殊的技巧，其思路并不复杂，本质上是一种很朴实的优化方法：
<table>
<tr><td>
<em>将任务拆分成多个小尺度的子任务，使它们可以并行执行，同时在执行过程中巧妙地处理冲突，尽可能减少锁的数量，缩小锁的粒度。</em>
</td></tr>
</table>
Patricia Trie MemTable 架构图：

![](images/ptrie_memtable/fig_struct.png)

为了应对高并发的场景，Patricia Trie MemTable 使用了 Thread Local Storage，有效降低了多线程协调的损耗。使得 Patricia Trie MemTable 能够有效地发挥出内部算法本身能力。

至于内部结构，Patricia Trie MemTable 使用了多个 Patricia Trie 组成的集合来分别承载不同写线程的写入任务，这样的方法可以有效应对高压并行写入。然而，在这个过程中，我们碰到了一个问题：

1. RocksDB 本身的限制：RocksDB 切换 MemTable 使用的方案是，MemTable 提供一个虚函数，告诉 RocksDB 该 MemTable 的实际内存用量，如果 RocksDB 觉得这个用量超过了限制（write_buffer_size），就会切换到一个新的 MemTable<br/>
  &nbsp;&nbsp;♦ 1.1 即便发生了切换，这个切换也不是立即生效的，因为可能还有其它线程正在对 MemTable 进行写入<br/>
  &nbsp;&nbsp;♦ 1.2 在 WriteBatch 中，不管 WriteBatch 有多大，一个 WriteBatch/BatchGroup 只会写一个 MemTable 
1. Patricia Trie 的实现上使用了单块大内存作为 MemPool，数据结构需要的内存块都在 MemPool 中分配，并且使用 MemPool 内的 Offset 代替指针实现数据结构上的各种链接，这种设计有[巨大的优势]()

结合上自动调节 Patricia Trie Set 所占用内存空间大小，使得这一结构的时空性能都很优秀。具体而言，

对于写入操作，Patricia Trie MemTable 会将写线程的写入点映射到对应的 Patricia Trie Set，再将数据写入。

而对于读请求，考虑到其占比较小，使用一个实时的堆状聚合器是再好不过的选择。这种堆状聚合器在点查询时（Get 操作），会将请求转发给每个 Patricia Trie Set，将下层返回值汇总回传给上层；而在持续查询过程中（Seek 操作），这个堆状聚合器会以多路归并器的形式工作，使用下层 Patricia Trie Set 的返回值更新缓存在聚合器中的数据，再回报给上层。

---

## 读取性能

Patricia Trie MemTable 的独特设计使得我们要详细地解释各类读操作的性能：

1. 对于每个 MemTable 实例，通过使用 InstanceTLS，每个写线程都有一个独立的 PatriciaTrie 对象
2. 对于每个读操作，需要逐个搜索所有的 InstanceTLS PatriciaTrie
   * 如果 MemTable 是通过 n 个写线程生成的，读的时候，就需要搜索 n 个 PatriciaTrie
3. 不管是 SkipList Memtable，还是 PatriciaTrie MemTable，读性能都可以按线程的数量 Scale。

所以我们只看**单线程读**的性能：

1. SkipList Memtable 的单线程读
2. Patricia Trie Memtable 在 1，4，6 个写线程的情况下的单线程读操作。

我们测得的读操作吞吐量的直观对比：

![](images/ptrie_memtable/get.png)

在 Get 操作上，Patricia Trie MemTable 明显快于 SkipList Memtable。

![](images/ptrie_memtable/seek.png)

在 Seek 操作上，Patricia Trie MemTable 在 6 个写线程时稍低于 Skiplist Memtable，这说明大略比例上，Patricia Trie 的效率是 Skiplist 的 6 倍左右。

需要特别指出的是，实际上由于 RocksDB 本身的开销，算法的运行效率并不等价于 Memtable 的效率，其实 Patricia Trie 的算法效率是要更高一些的，若要得出一个关于算法效率相对精确的结果，请参阅文末的注解。
<hr/>
在读写混合时，由于 Patricia Trie MemTable 算法的优越性，在单一写线程时的混合吞吐量（Put，Get，Seek操作），一样有很大的优势。

<br/><br/>

Put，Get，Seek 线程数均为 1 时的混合吞吐量：

<img src="images/ptrie_memtable/mixed.png" width="66%" height="66%">

---

通过上文的分析，我们可以得出，Patricia Trie MemTable 在保障了读性能的情况下，大大优化了 Memtable 的写入性能，吞吐量远超原生的 SkipList MemTable，是其效率的四倍以上。

至此，我们简要的介绍了为高压写场景优化的 Patricia Trie MemTable，更多关于 TerarkDB 的信息与资料，欢迎访问我们的[官网](http://www.terark.com/zh/index)。

---

### 关于算法运行速度的简单分析：

由于 RocksDB 本身需要消耗一定的时间，所以为了计算算法本身的运行速度，需要刨除 RocksDB 消耗的时间。

为简便，不妨设线程数为 n, 数据尺寸为 s, RocksDB 层的处理速度为 v<sub>r</sub>。

而 v<sub>p</sub>，v<sub>s</sub> 分别是 Patricia Trie 与 SkipList 的处理速度，t<sub>p</sub>，t<sub>s</sub> 分别是 Patricia Trie 与 SkipList 的运行时间。

对于读操作的情况，具体有，

![](images/ptrie_memtable/eq1.svg)

显然，

![](images/ptrie_memtable/eq2.svg)

结合上文的数据，可以得出 Patricia Trie 的算法效率约是 SkipList 的 7.3 倍。

而对于写操作来说，我们可以列出如下的方程 : 

![](images/ptrie_memtable/eq3.svg)

其中，t<sub>r</sub> 是 RocksDB 层的所占用的时间。

又因为我们测得 Patricia Trie Memtable 的 Put 操作占了整个写入流程 49% 的时间，

所以结合测试数据可以得出 Patricia Trie 的写效率约是 Skiplist 的 7.35 倍。