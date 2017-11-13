在**特殊的** CO-Index 中，除了 [[UintIndex]]，还有 CompositeUintIndex: 有个 Uint 值在一定范围内的前缀，并且有一定的区分度。

引入该 Index 的目的又是什么呢？

## 仍以 MySQL 为例
还是 [[UintIndex]] 中的那个表：
```mysql
CREATE TABLE Student(
    id INT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(255) INDEX,
    dorm_id INT KEY,
    -- others ...
);
```
这次我们看 dorm_id（宿舍ID），我们知道，一个宿舍可能也就 4~8 个学生，所以，作为 Secondary Index 的 dorm_id 是有足够区分度的。

在 MyRocks 中，`Secondary Key` 的逻辑结构如下：
<table><tr><td>PrefixID</td><td>SecondaryKey</td><td>PrimaryKey</td></tr></table>

### 当索引是 unique 索引时
此时 `SecondaryKey` 和 `PrimaryKey` 是一对一的，这个索引可以看成是一个 `map<SecondaryKey, PrimaryKey>`。这个优化实现就非常简单了: 
* 以 [[UintIndex]] 的方式对待 `Key Value Map` 的 `Key`
* 后面的 `PrimaryKey`，直接以数组的形式保存，我们只考虑 PrimaryKey 为定长的情况
  * PrimaryKey 为变长(例如String)时，占用空间可能会过多，此时将整个 `SecondaryKey + PrimaryKey` 使用 Nested Succinct Trie 表达会更合算

### 当索引非唯一时
此时同一个 `SecondaryKey` 可能会对应多个 `PrimaryKey`，这个索引就可以看成是一个 `map<SecondaryKey, vector<PrimaryKey> >` 