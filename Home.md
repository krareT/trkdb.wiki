# TerarkDB Documentation

World's fastest storage engine with best compression, powered by Terark searchable compression technologies. Built for general purpose, optimized for read heavy scenarios.

TerarkDB is a product of [Terark](http://www.terark.com), it is basically a RocksDB distribution that uses Terark algorithms.

By using TerarkDB, you'll be able to store more data on disk (3x+ more than snappy), load more data into memory, and improve read performance greatly! All data is accessed at memory speed!

**[TerarkDB](https://github.com/Terark/terarkdb) = [Our RocksDB](https://github.com/Terark/rocksdb) + [terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb)**
- [Our RocksDB](https://github.com/Terark/rocksdb) is open source and can be compiled by yourself
- [terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb) is open source but can **NOT** be compiled by yourself

## Notes
- Without `terark-zip-rocksdb`, [Our RocksDB](https://github.com/Terark/rocksdb) works same as [Official RocksDB](https://github.com/facebook/rocksdb)
- Without a license, `terark-zip-rocksdb` is running on trial mode, it will expire after one month, DO NOT use it in production. For production use, please contact us to get a commercial license

## 1. Compile and Download
<ul>
<li>
Compile <a href="https://github.com/terark/rocksdb">our modified rocksdb</a> by yourself
<pre>
  git clone https://github.com/terark/terarkdb.git
  cd  terarkdb
  git submodule init
  git submodule update
  make -C rocksdb shared_lib DEBUG_LEVEL=0
</pre>
</li>
<li>
<a href="http://www.terark.com/download/terarkdb/latest">Download precompiled terark-zip-rocksdb</a>
  <ul>
   <li>You can not compile [terark-zip-rocksdb](https://github.com/terark/terark-zip-rocksdb) by yourself
   </li>
   <li>Without <code>terark-zip-rocksdb</code>, our modified rocksdb works exactly the same as official rocksdb
   </li>
  </ul>
</li>
</ul>

## 2. Try TerarkDB
- [[Try TerarkDB With Minimal Effort]]
  - If you want to try TerarkDB the quickest way, do not need to re-compile your existing application.
- [[Try TerarkDB With Full Features]]
  - If you want to try TerarkDB's full features (e.g. more granular control on TerarkDB), with a little change of your existing application code.

## 3. Tuning Guide

[[Tuning Guide]]

## 4. License
This software is open source.

### 4.1 submodule rocksdb
[submodule rocksdb](https://github.com/Terark/rocksdb) is our fork of rocksdb and can be compiled by yourself.

[License of submodule rocksdb](https://github.com/Terark/rocksdb/blob/master/LICENSE) is same as offical rocksdb(BSD clause 3).

### 4.2 submodule terark-zip-rocksdb
[submodule terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb) implements an SSTable for [submodule rocksdb](https://github.com/Terark/rocksdb), [terark-zip-rocksdb license](https://github.com/Terark/terark-zip-rocksdb/blob/master/LICENSE) is Apache 2.0, with NOTES:
  * You can read or redistribute or use the source code under Apache 2.0 license
  * You can not compile this software by yourself, since this software depends on our proprietary core algorithms, which requires a commercial license
  * You can [download](http://www.terark.com/download/terarkdb/latest) the precompiled binary library of this software

## 5. Contacts
- [Terark.com](http://www.terark.com)
- contact@terark.com
