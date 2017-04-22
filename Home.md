# TerarkDB Documentation

## [TerarkDB](https://github.com/Terark/terarkdb) = [terark rocksdb](https://github.com/Terark/rocksdb) + [terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb)
- [terark rocksdb](https://github.com/Terark/rocksdb) is open source and can be compiled by yourself
- [terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb) is open source but can **NOT** be compiled by yourself

`terark-zip-rocksdb` is mainly for a `RocksDB`'s `SSTable` implementation: `TerarkZipTable`.

`TerarkZipTable` use terark's searchable compression technology and achieved all of these:<br/>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;(1) much higher random read performance<br/>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;(2) much higher compression ratio (disk file is much smaller)<br/>
&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;(3) much lower memory usage (use [mmap](http://man7.org/linux/man-pages/man2/mmap.2.html), no double caching)

We forked [official rocksdb](https://github.com/facebook/rocksdb) as [terark rocksdb](https://github.com/Terark/rocksdb) and changed for better support `TerarkZipTable`(in [terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb)).

Now by using `TerarkDB`, you are able to store more data on disk (3x+ more than snappy), and load more data into memory, and improve read performance greatly! All data is accessed at memory speed!

## Notes
- Without `terark-zip-rocksdb`, [terark rocksdb](https://github.com/Terark/rocksdb) works same as [official rocksdb](https://github.com/facebook/rocksdb)
- Without a license, `terark-zip-rocksdb` is running on trial mode, it will expire after one month, **DO NOT** use it in production. For production use, please [contact us](mailto:contact@terark.com) to get a commercial license

## 1. Compile and Download
<ul>
<li>
<strong>Compile <a href="https://github.com/terark/rocksdb">terark rocksdb</a> by yourself</strong>
<pre>
  git clone https://github.com/terark/terarkdb.git
  cd  terarkdb
  git submodule init
  git submodule update
  make -C rocksdb shared_lib DEBUG_LEVEL=0
</pre>
</li>
<li>
<strong><a href="http://www.terark.com/download/terarkdb/latest">Download precompiled terark-zip-rocksdb</a></strong><br/>
<strong>Remember:</strong>
  <ul>
   <li>You can not compile <a href="https://github.com/terark/terark-zip-rocksdb">terark-zip-rocksdb</a> by yourself
   </li>
   <li>Without <code>terark-zip-rocksdb</code>, <code>terark rocksdb</code> works exactly the same as <code>official rocksdb</code>
   </li>
  </ul>
The download file names like:
  <ul>
   <li>terark-zip-rocksdb-Linux-x86_64-g++-5.4-<code>bmi2-1</code>.tgz<br/>
       &nbsp;&nbsp;&nbsp;<code>bmi2-1</code> means this software can only run on intel-haswell or newer CPU
   </li>
   <li>terark-zip-rocksdb-Linux-x86_64-g++-5.4-<code>bmi2-0</code>.tgz<br/>
       &nbsp;&nbsp;&nbsp;<code>bmi2-0</code> means this software can run on older CPU (but the CPU must support popcnt & SSE4.2)
   </li>
  </ul>
The downloaded package contains all dependencies you need as below:
<pre>
  $ cd terark-zip-rocksdb-Linux-x86_64-g++-4.8-bmi2-1/lib
  # just show filename and symbol links
&nbsp;
  $ ls -l libterark*-r.so # "-r" for "release version"
  libterark-core-g++-4.8-r.so
  libterark-core-r.so -> libterark-core-g++-4.8-r.so
  libterark-fsa-g++-4.8-r.so
  libterark-fsa-r.so -> libterark-fsa-g++-4.8-r.so
  libterark-zbs-g++-4.8-r.so
  libterark-zbs-r.so -> libterark-zbs-g++-4.8-r.so
  libterark-zip-rocksdb-g++-4.8-r.so
  libterark-zip-rocksdb-r.so -> libterark-zip-rocksdb-g++-4.8-r.so
&nbsp;
  $ ls -l libterark*-d.so # "-d" for "debug version"
  libterark-core-d.so -> libterark-core-g++-4.8-d.so
  libterark-core-g++-4.8-d.so
  libterark-fsa-d.so -> libterark-fsa-g++-4.8-d.so
  libterark-fsa-g++-4.8-d.so
  libterark-zbs-d.so -> libterark-zbs-g++-4.8-d.so
  libterark-zbs-g++-4.8-d.so
  libterark-zip-rocksdb-d.so -> libterark-zip-rocksdb-g++-4.8-d.so
  libterark-zip-rocksdb-g++-4.8-d.so
</pre>
</li>
</ul>

## 2. Now, you can try TerarkDB
- [[Try TerarkDB With Minimal Effort]]
  - If you want to try TerarkDB the quickest way, do not need to re-compile your existing application.
- [[Try TerarkDB With Full Features]]
  - If you want to try TerarkDB's full features (e.g. more granular control on TerarkDB), with a little change of your existing application code.

## 3. Restrictions
- User comparator is not supported, you should encode your keys byte lexical order
- `EnvOptions::use_mmap_reads` must be `true`, can be set by `DBOptions::allow_mmap_reads`

## 4. Tuning Guide

[[Tuning Guide]]

## 5. License
This software is open source.

### 5.1 submodule rocksdb
[submodule rocksdb](https://github.com/Terark/rocksdb) is our fork of rocksdb and can be compiled by yourself.

[License of submodule rocksdb](https://github.com/Terark/rocksdb/blob/master/LICENSE) is same as offical rocksdb(BSD clause 3).

### 5.2 submodule terark-zip-rocksdb
[submodule terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb) implements an SSTable for [submodule rocksdb](https://github.com/Terark/rocksdb), [terark-zip-rocksdb license](https://github.com/Terark/terark-zip-rocksdb/blob/master/LICENSE) is Apache 2.0, with NOTES:
  * You can read or redistribute or use the source code under Apache 2.0 license
  * You can not compile this software by yourself, since this software depends on our proprietary core algorithms, which requires a commercial license
  * You can [download](http://www.terark.com/download/terarkdb/latest) the precompiled binary library of this software

## 6. Contacts
- [Terark.com](http://www.terark.com)
- contact@terark.com
