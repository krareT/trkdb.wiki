## 背景
在某互联网公司做 TerarkSQL(TerarkDB + MySQL) 的 POC 时，有一个场景，Terark-SQL 的表现远不如预期，写入速度甚至只有官方原版 MySQL 的 70%。这是我们万万不能接受的一个结果，经过仔细排查，我们发现，SkipList 相关的时间开销（主要是 Comparator 耗时）占了 60% 以上！

在这个场景中，数据条目数量非常大（20 多亿条），但表的结构很简单，类似这样：
```sql
CREATE TABLE Counting(
    name     varchar(100) PRIMARY KEY, # 实际平均长度约 30 字节
    count    INT(10)
```
每天会进行一次批量数据更新，大约更新 1亿条 数据，这个更新过程，MySQL 原版需要 12分钟，TerarkSQL 需要 17分钟。

在 MyRocks(RocksDB+MySQL) 中，`Counting` 表对应到存储引擎上：name 字段就是 key，count 字段是 value，对于一般的场景，value 尺寸是远大于 key 的，但在这个场景中，key 的尺寸却远大于 value，一下就命中了 MyRocks 的软肋……

虽然锅是 MyRocks 的，但客户只看结果，不管你在其他方面表现有多好，只要有一个地方不好，就会失去客户的认可。

## 第一次尝试：使用 rbtree

我们启用自己的 MemTable: rbtree，基于红黑树的的 MemTable，结果有一点改善，从 17分钟降到了 15分钟，仍然比 InnoDB 的 12分钟要慢。

## 第二次尝试：使用 Patricia Trie
