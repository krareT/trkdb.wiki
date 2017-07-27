# 我们修改的 RocksDB bug

对外，TerarkDB 使用 rocksdb 作为 API，去兼容各种基于 rocksdb 的系统和应用。

对内，TerarkDB 作为 rocksdb 的一个 SSTable 实现，plugin 到 rocksdb。

不同的是，TerarkDB 默认使用 universal compaction，而 rocksdb 原版默认使用 level compaction。虽然总体上，rocksdb 的代码质量比较一般，但是 level compaction 经过了严酷的测试和广泛的实际应用，从而 bug 更少，特殊优化更多。

rocksdb 发展至今，绝大部分使用场景都是以下组合:

| 组件 | 实现 |
|--------|------------------|
|  MemTable | skip list |
|   SSTable | block based table |
|compaction style|level compaction|

## universal compaction 的 allow\_trivial\_move

