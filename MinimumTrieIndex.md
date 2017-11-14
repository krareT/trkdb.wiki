Nested Succinct Trie 作为变长 Key 的索引，有优异的压缩率和随机搜索性能，不足之处是顺序遍历的性能较差。

我们发现，很多 Key 集合有一些特征可以利用：抽取每个 Key 的`最短可区分前缀`，对这个前缀集合创建一个 Trie 树，每个 Key 前缀对应的后缀，以另外的方式存储……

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
这次我们看 `name` 的  Secondary Index，在 MyRocks 中，`Secondary Key` 的逻辑结构如下：
<table><tr><td>PrefixID</td><td>SecondaryKey</td><td>PrimaryKey</td></tr></table>

SST Builder 并不知道索引的 Schema，在把 `PrefixID` 剔除之后，剩余的部分是 `name+id`，SST Builder 并不知道 Key 的