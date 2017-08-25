## 简单概括
1. API 接口兼容 RocksDB
1. 随机读更快
1. 压缩率更高（磁盘空间占用）
1. 内存用量更小（对压缩文件使用 mmap, 没有双缓存问题）

## 技术实现
1. 对 RocksDB 本身做了少量修改
1. 替换了 RocksDB 的 SST(Static Sorted Table) 实现，即 TerarkZipTable

## TerarkZipTable
`TerarkZipTable` 是将 Terark 特有的压缩技术 CO-Index 和 PA-Zip，适配到 RocksDB 的 SST 接口。从而将技术落地到工程：兼容整个 RocksDB 生态。

1. CO-Index 全称 Compressed Ordered Index
主要使用 Nest Succinct Trie 实现，用来压缩 Key 集合，可以直接在压缩的数据上搜索，将 Key 映射到一个内部的整数 ID

2. PA-Zip 全称 Point Accessible Zip
是一种全局压缩技术，用来压缩 Value 集合，可以直接在压缩的数据上根据整数 ID 定点提取单条 Value

## 参数调整及优化
1. 使用 universal compaction，减小写放大
1. 扩大 memtable，减小 L0 to L0 compact
1. 如果写入量很高，可以仅对底层 Level(level 数字更大) 的 SST 使用 Terark，高层 Level 使用 RocksDB 原生 SST<br/>
   默认所有 Level 都使用 Terark ，主要是为了平衡读写性能，因为高层 Level 一般访问更频繁，使用 Terark SST 内存消耗更小，从而改善总体性能


更多信息，请参考 [TerarkDB 文档](首页)

