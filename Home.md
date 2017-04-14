# TerarkDB Documentation

World's fastest storage engine with best compression, powered by Terark searchable compression technologies. Built for general purpose, optimized for read heavy scenarios.


TerarkDB is a product of [Terark](http://www.terark.com), it is basically a RocksDB distribution that uses Terark algorithms.

By using TerarkDB, you'll be able to store more data on disk (3x+ more than snappy), load more data into memory, and improve read performance greatly! All data is accessed at memory speed!


## 1. Try TerarkDB
- [[Command Line Tools | Command Line Tools]]
  - If you want to experience TerarkDB's algorithms on your own dataset.
- [[Try TerarkDB With Minimal Effort | Try TerarkDB With Minimal Effort]]
  - If you want to try TerarkDB the quickest way, do not need to re-compile your existing application.
- [[Try TerarkDB With Full Features|Try TerarkDB With Full Features]]
  - If you want to try TerarkDB's full features (e.g. more granular control on TerarkDB), with a little change of your existing application code.

## 2. Tuning Guide

[[Tuning Guide]]

## 3. License
This software is open source.

### 3.1 submodule rocksdb
[submodule rocksdb](https://github.com/Terark/rocksdb) is our fork of rocksdb and can be compiled by yourself.

[License of submodule rocksdb](https://github.com/Terark/rocksdb/blob/master/LICENSE) is same as offical rocksdb(BSD clause 3).

### 3.2 submodule terark-zip-rocksdb
[submodule terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb) implements an SSTable for [submodule rocksdb](https://github.com/Terark/rocksdb), [terark-zip-rocksdb license](https://github.com/Terark/terark-zip-rocksdb/blob/master/LICENSE) is Apache 2.0, with NOTES:
  * You can read or redistribute or use the source code under Apache 2.0 license
  * You can not compile this software by yourself, since this software depends on our proprietary core algorithms, which requires a commercial license
  * You can [download](https://github.com/Terark/terarkdb) the precompiled binary library of this software

## 4. Contacts
- [Terark.com](http://www.terark.com)
- contact@terark.com
