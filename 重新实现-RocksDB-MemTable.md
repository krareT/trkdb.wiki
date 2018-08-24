## 背景
在某互联网公司做 TerarkSQL(TerarkDB + MySQL) 的 POC 时，有一个场景，TerarkSQL 的表现远不如预期，写入速度甚至只有官方原版 MySQL 的 70%。这是我们万万不能接受的一个结果，经过仔细排查，我们发现，SkipList 相关的时间开销（主要是 Comparator 耗时）占了 60% 以上！

在这个场景中，数据条目数量非常大（20 多亿条），但表的结构很简单，类似这样：
```sql
CREATE TABLE Counting(
    name     varchar(100) PRIMARY KEY, # 实际平均长度约 30 字节
    count    INT(10)
);
```
每天会进行一次批量数据更新，大约更新 1亿条 数据，这个更新过程，MySQL 原版需要 12分钟，TerarkSQL 需要 17分钟。

在 MyRocks(RocksDB+MySQL) 中，`Counting` 表对应到存储引擎上：name 字段就是 key，count 字段是 value，对于一般的场景，value 尺寸是远大于 key 的，但在这个场景中，key 的尺寸却远大于 value，一下就命中了 MyRocks 的软肋……

虽然锅是 MyRocks 的，但客户只看结果，不管你在其他方面表现有多好，只要有一个地方不好，就会失去客户的认可。

## RocksDB 的 MemTable
架构上，RocksDB MemTable 的设计目标是可插拔的不同实现的，在具体实现上，RocksDB 使用 SkipList 作为默认的 MemTable，其最大的优点是可以并发插入。

然而，RocksDB MemTable 的架构设计实际上有诸多的问题：

1. MemTable 不允许插入失败：每个 MemTable 有内存上限（`write_buffer_size`），是否达到内存上限，通过一种很猥琐的方式来判定：
   * MemTable 需要自己实现一个虚函数，用来报告自己的内存用量
   * `管理层`根据 MemTable 报告的内存用量，决定是否冻结当前 MemTable 并创建新的 MemTable
   * 如此，引发了一个很严重的问题：[#4056](https://github.com/facebook/rocksdb/issues/4056)
   * 这个缺陷非常致命，直接导致内存用量无法精确控制，严重阻碍优化方案的实现；更致命的是相关的代码错综复杂，几乎无法修改，我们进行了大量的尝试，最终还是只能放弃，退回到次优化的实现
2. MemTable 限死了 KeyValue 的编码方式：都由带 var int 前缀的方式编码，这又带来了至少两个严重的问题：
   <br/>&nbsp;&nbsp;&nbsp;(1) var int 解码需要 CPU 时间，并且 key value 都无法自然对齐（对齐到 4 字节或 8 字节）
   <br/>&nbsp;&nbsp;&nbsp;(2) 新的 MemTable 无法使用别的存储方式，例如基于 Trie 树的 MemTable 不需要保存 Key，而是在搜索/扫描的过程中重建 Key
   * 这个缺陷可以通过重构来解决，我们已经提交了相关的 pull request
3. 工厂机制形同摆设，新的 MemTable 不能无缝 plugin，这个缺陷我们也提交了相关的 pull request

架构上的改进，如果没有高效的实现来验证，总是缺乏一些说服力，我们经过不懈的努力，在算法层面获得了 5 倍以上的性能提升，同时 MemTable 的内存用量还大大降低。当然，这个提升，在整个系统层面会被其它部分拖后腿，最终效果是：在 MyRocks 中的一些场景下，我们可以获得 40% 的性能提升。

## 第一次尝试：使用 rbtree

我们启用自己的 MemTable: rbtree，基于红黑树的的 MemTable，红黑树最坏情况下的理论时间复杂度优于 SkipList，但是不支持并发写。

最终的测试结果有一点改善，从 17分钟降到了 15分钟，仍然比 InnoDB 的 12分钟要慢。

## 第二次尝试：使用动态 Patricia Trie

我们知道，Trie 是一种 DFA（确定性的有穷自动机），Patricia Trie 是附加了路径压缩的自动机，而自动机天生就是用来做匹配和搜索的。

并且，TerarkDB 中，TerarkZipTable 的索引就是用了 NLT(Nested Louds Trie)，更全面准确的名称，应该是：Nested Louds Succinct Patricia Trie。但 NLT 是静态的，创建之后不可修改，只能用在创建之后无需修改的 SST 上，不能用在需要动态插入数据的 MemTable 上。

早在多年前，我们就把自动机算法引入了常规的工程实践中，例如 [把自动机用作 Key-Value 存储](http://nark.cc/p/?p=172)，如果使用我们已有的技术，可以实现基于 DFA 的 MemTable，但是预期中的性能肯定不够高，内存占用也会比较大。

## 实现一个 Dynamic Patricia Trie
很多人可能会想到 Double Array Trie，但是，在这里，必须断了 Double Array Trie 这个念头。

这个 Dynamic Patricia Trie 是要为 MemTable 服务的，所以性能需求十分苛刻，按照预期：

1. 插入性能至少要达到 rbtree 的 150%
2. 精确搜索的性能至少要达到 rbtree 的 300%
3. 范围搜索 (lower_bound 语义) 至少要与 rbtree 持平
4. 最坏情况下的内存占用不能超过 rbtree

### 设计思想
1. 使用 MemPool，用 uint32 偏移代替 64 bit 指针
   * 偏移对齐到 4，寻址空间扩大 4 倍，从 4G 扩大到 16G
3. 使用 Copy On Write 解决并发问题
4. 多个并发级别: 

|并发级别|限制条件|
|-------|--------|
|NoWriteReadOnly|只读，不可修改|
|SingleThreadStrict|插入**导致** Iterator 失效|
|SingleThreadShared|插入**保持** Iterator 有效|
|OneWriteMultiRead|插入**保持** Iterator 有效|
|OneWritePerSubTrie|同 OneWriteMultiRead，但是多个 SubTrie 可以同时写|
|*MultiWriteMultiRead*|*插入**保持** Iterator 有效*|

### 内存分配
*在自动机的语境中，**结点**与**状态**是等价的，文中有些地方会两者混用，比如：**孩子结点**，**终止状态**。*

- 首先，内存池是必需的：内存分配释放必须要快
- 其次，内存池仅包含单块内存：内存地址 = 内存池基地址 + 池内偏移

从内存池中分配出来的内存块用一个整数偏移来表示，偏移和尺寸都对齐到 4，这样做有两个好处：
1. 性能更高：CPU 访问对齐的数据更快
1. 寻址能力更大：32 位的寻址能力是 4GB，对齐到 4，寻址能力就扩大到 16GB

为了最小化内存用量，光是把 64 位的指针换成 32 位的偏移是远远不够的：
1. 一个 `Patricia Trie` 结点最多有 `256` 个孩子指针
1. 最大需要 254 字节的压缩路径（保存字符串）
1. 如果该结点是终止状态，还需要 `ValueSize` 大小的空间保存该节点对应的 value
1. 结点的最大尺寸超过 1KB
1. 一般情况下，结点的平均尺寸也就 10 字节左右

所以，结点的大小不能是固定的，而是**按需分配**！

#### Copy On Write & Access Token
写线程插入一条数据，会修改一些结点，在多线程场景下……

Copy On Write 不用再解释。

Access Token 包含 Reader Token 和 WriterToken，它表示，每个 Token 可以通过某种方式持有对一些结点结点的引用，在该 Token Invalidate 这些引用之前，这些引用必须保持有效。

严格讲，只有 Access Token 是必须的：如果结点大小是固定的，并且不是带有路径压缩的 Patricia Trie，那么：
1. 每个结点都有 256 个孩子结点的指针，NULL 指针表示该孩子不存在
1. 修改指针是原子操作，从而我们可以原子性地在父节点中修改一个指向孩子结点的指针
   - 这个修改需要使用 CAS 操作，如果 CAS 失败，则重试整个操作（例如整个 `Insert(Key,Value)` 操作）

从而，我们只需要确保，即便孩子指针已被修改为新值，旧的仍然被 Token 引用的孩子继续保持有效，那么，其它并发的操作就是有效的：要么访问新值，要么访问旧值，绝对不会出现未定义行为。在这里，只有 Access Token，没有 Copy On Write。

现在，结点的尺寸和布局不是固定的，修改无法通过原子操作完成，只能对整个读操作和整个写操作加锁，然而，即便使用读写锁，性能的损失也非常巨大。

所以，我们采用了 Copy On Write 机制：一个写操作（例如整个插入操作）所有的修改，都是在源结点的拷贝上进行修改，所有的新结点（和新节点上面的链接关系）完全构造好之后，再修改父结点上的指针。此时，需要结合 Copy On Write 与 Access Token。

#### 1. NoWriteReadOnly
这个场景最简单：
1. Patricia Trie 完全创建好，不再需要修改，只有读操作
1. 持久化到文件的 Patricia Trie 从文件加载(mmap)进来，只读，不写
1. 只有读操作，不需要 Token，并发(读)能力最大

#### 2. SingleThreadStrict
单线程，不需要任何并发控制，也不需要 Token，修改会导致之前的 Iterator 失效。牺牲了这么多特性，获得的收益有：
1. 不需要 Copy On Write，可以对结点原地修改
1. 不需要 Access Token
1. 分配结点时，如果超出了内存池的容量，可以 realloc 一块更大内存

#### 3. SingleThreadShared
单线程情况下，很多时候，我们需要保证修改操作不会破坏已有的 Iterator，此时：
1. 需要 Copy On Write
1. 需要 Reader Token，但不需要 Writer Token
1. 可以 realloc

#### 4. OneWriteMultiRead
一个写线程，多个读线程
1. 写线程分配内存时不需要加锁，甚至连连 Lock Free 都不需要。
1. 需要 Reader Token，但不需要 Writer Token
1. 不能 realloc，从而内存池的容量必须一开始就固定下来
   * 因为整个内存池中只有一大块内存，realloc 会导致整块内存被搬移到其它位置并释放原内存块，而其他线程可能正在读取原内存块。

因为写操作不需要加锁，所以写性能可以达到极致，实测和 SingleThread 几乎相同。

#### 5. OneWritePerSubTrie
多个 SubTrie 共用一个内存池，对没有 SubTrie，可以有一个写线程，多个读线程
1. 使用 Lock Free 内存池，减小内存分配释放的开销
1. 需要 Reader Token，但不需要 Writer Token
   * 每个 SubTrie 拥有自己的 Reader Token List，从而减小 List 锁冲突
1. 不能 realloc，这一点和 OneWriteMultiRead 相同

虽然共用一个内存池，但多个 SubTrie 可以并发写，一开始的设计中没有这个并发级别，在 RocksDB `WriteBatchWithIndex` 的实现过程中，我们发现，如果有这样一个并发级别，对多个 ColumnFamily 的支持会更好。

#### 6. MultiWriteMultiRead
最彻底的并发：
1. 使用 Lock Free 内存池，减小内存分配释放的开销
1. 需要 Reader Token，也需要 Writer Token
1. 不能 realloc

在实测中，多核 CPU 上使用多线程并发插入，性能反而比单线程插入大幅下降……



经过一个多月紧张的开发，我们达到了远超预期的结果（参见以下表格），表格中的缩写解释：
- **OPS** 表示每秒**插入**或**搜索**多少个 Key，**吞吐率**表示每秒**插入**或**搜索**的 Key 的总长度
- **顺序插入** 或 **顺序搜索** 表示按照 Key 的 Bytewise 顺序从小到大执行插入或搜索
- **倍率** 指 rbtree 或 sort 的性能是 Patricia Trie 的百分之多少
- **顺序 LB** 和 **随机 LB** 中的 **LB** 指 `lower_bound`

作为对比，我们在表中加入出了 sort 列，相当于对一个 `StringVector` 的操作
- `StringVector` 进行了深度优化：
  - 使用一块连续内存保存所有的 StringData
  - 另外一块连续内存是索引，指向 StringData 中的偏移和相应 String 的长度
- sort 列的**插入**指在 `StringVector` 上逐个 Append String，然后进行排序
  - Append 开始前预分配大小刚够容纳所有 String 的内存
- sort 列的**搜索**指在 `StringVector` 上使用 std::lower_bound 语义执行搜索

<table>
<tr>
  <th rowspan="3" valign="top">
     FileList<br/>作为<br/>测试数据
  </th>
  <td align="left" colspan="8">
    avglen = 76.362 &nbsp;&nbsp;&nbsp; lines = 1,307,768 &nbsp;&nbsp;&nbsp; size = 101,171,201
  </td>
</tr>
<tr>
  <th colspan="3">RbTree</th>
  <th colspan="3">sort</th>
  <th colspan="2">PatriciaTrie</th>
</tr>
<tr>
  <th>OPS<br/>M/s</th>
  <th>吞吐率<br/>MB/s</th>
  <th>倍率<br/>%</th>
  <th>OPS<br/>M/sec</th>
  <th>吞吐率<br/>MB/s</th>
  <th>倍率<br/>%</th>
  <th>OPS<br/>M/sec</th>
  <th>吞吐率<br/>MB/s</th>
</tr>
<tr>
  <td>内存占用</td>
  <th align="center" colspan="2">194.023 MB</th>
  <td align="right">483.45%</td>
  <th align="center" colspan="2">110.326 MB</th>
  <td align="right">274.90%</td>
  <th align="center" colspan="2">40.133 MB</th>
</tr>
<tr>
  <td>顺序插入</td>
  <td align="right">1.808</td>
  <td align="right">138.06</td>
  <td align="right">57.96%</td>
  <td align="right">2.423</td>
  <td align="right">185.06</td>
  <td align="right">77.69%</td>
  <td align="right">2.574</td>
  <td align="right">238.22</td>
</tr>
<tr>
  <td>随机插入</td>
  <td align="right">0.632</td>
  <td align="right">48.25</td>
  <td align="right">38.32%</td>
  <td align="right">1.267</td>
  <td align="right">96.75</td>  
  <td align="right">76.84%</td>  
  <td align="right">1.649</td>
  <td align="right">125.91</td>
</tr>
<tr>
  <td>顺序点查</td>
  <td align="right">2.943</td>
  <td align="right">224.70</td>
  <td align="right">51.08%</td>
  <td align="right">2.527</td>
  <td align="right">192.94</td>
  <td align="right">43.85%</td>
  <td align="right">5.761</td>
  <td align="right">439.93</td>
</tr>
<tr>
  <td>随机点查</td>
  <td align="right">0.626</td>
  <td align="right">47.82</td>
  <td align="right">33.90%</td>
  <td align="right">1.251</td>
  <td align="right">95.55</td>
  <td align="right">36.91%</td>
  <td align="right">1.769</td>
  <td align="right">135.11</td>
</tr>
<tr>
  <td>顺序 LB</td>
  <td align="right">2.943</td>
  <td align="right">224.70</td>
  <td align="right">51.08%</td>
  <td align="right">2.527</td>
  <td align="right">192.94</td>
  <td align="right">43.85%</td>
  <td align="right">5.761</td>
  <td align="right">439.93</td>
</tr>
<tr>
  <td>随机 LB</td>
  <td align="right">0.626</td>
  <td align="right">47.82</td>
  <td align="right">33.90%</td>
  <td align="right">1.251</td>
  <td align="right">95.55</td>
  <td align="right">36.91%</td>
  <td align="right">1.769</td>
  <td align="right">135.11</td>
</tr>
</table>

<table>
<tr>
  <th rowspan="3" valign="top">
     RandKey<br/>作为<br/>测试数据
  </th>
  <td align="left" colspan="8">
    avglen = 5.982 &nbsp;&nbsp;&nbsp; lines = 865,910 &nbsp;&nbsp;&nbsp; size = 6,045,903
  </td>
</tr>
<tr>
  <th colspan="3">RbTree</th>
  <th colspan="3">sort</th>
  <th colspan="2">PatriciaTrie</th>
</tr>
<tr>
  <th>OPS<br/>M/s</th>
  <th>吞吐率<br/>MB/s</th>
  <th>倍率<br/>%</th>
  <th>OPS<br/>M/sec</th>
  <th>吞吐率<br/>MB/s</th>
  <th>倍率<br/>%</th>
  <th>OPS<br/>M/sec</th>
  <th>吞吐率<br/>MB/s</th>
</tr>
<tr>
  <td>内存占用</td>
  <th align="center" colspan="2">67.526 MB</th>
  <td align="right">334.90%</td>
  <th align="center" colspan="2">12.973 MB</th>
  <td align="right">53.04%</td>
  <th align="center" colspan="2">24.457 MB</th>
</tr>
<tr>
  <td>顺序插入</td>
  <td align="right">2.36</td>
  <td align="right">14.10</td>
  <td align="right">42.11%</td>
  <td align="right">6.89</td>
  <td align="right">41.24</td>
  <td align="right">123.17%</td>
  <td align="right">5.60</td>
  <td align="right">33.49</td>
</tr>
<tr>
  <td>随机插入</td>
  <td align="right">1.29</td>
  <td align="right">7.74</td>
  <td align="right">31.00%</td>
  <td align="right">3.49</td>
  <td align="right">20.89</td>  
  <td align="right">83.73%</td>  
  <td align="right">4.17</td>
  <td align="right">24.95</td>
</tr>
<tr>
  <td>顺序点查</td>
  <td align="right">5.43</td>
  <td align="right">32.46</td>
  <td align="right">21.23%</td>
  <td align="right">6.42</td>
  <td align="right">38.38</td>
  <td align="right">25.09%</td>
  <td align="right">25.57</td>
  <td align="right">152.94</td>
</tr>
<tr>
  <td>随机点查</td>
  <td align="right">1.27</td>
  <td align="right">7.60</td>
  <td align="right">10.53%</td>
  <td align="right">2.14</td>
  <td align="right">12.79</td>
  <td align="right">17.72%</td>
  <td align="right">12.07</td>
  <td align="right">72.20</td>
</tr>
<tr>
  <td>顺序 LB</td>
  <td align="right">5.72</td>
  <td align="right">34.24</td>
  <td align="right">34.02%</td>
  <td align="right">6.69</td>
  <td align="right">40.00</td>
  <td align="right">39.75%</td>
  <td align="right">16.82</td>
  <td align="right">100.64</td>
</tr>
<tr>
  <td>随机 LB</td>
  <td align="right">1.30</td>
  <td align="right">7.76</td>
  <td align="right">14.10%</td>
  <td align="right">2.153</td>
  <td align="right">12.88</td>
  <td align="right">23.39%</td>
  <td align="right">9.21</td>
  <td align="right">55.06</td>
</tr>
</table>

- shuf 列的顺序插入指生成 `vector<size_t>`，shuf 列的随机插入指按照 shuf 序填充 `StringVector`：从源中随机取，往目标中顺序填


1. 插入性能大约是 rbtree 的 200%
2. 精确搜索的性能至少要达到 rbtree 的 300%
3. 范围搜索 (lower_bound) 至少要与 rbtree 持平
4. 最坏情况下的内存占用不能超过 rbtree

