# Try TerarkDB With Minimal Effort

## Steps to try TerarkDB
- Compile RocksDB
- Download TerarkDB's plugin
- Run your test cases

## 1. Introduction
There are multiple ways to try TerarkDB, the simplest way is to compile a modified RocksDB and set a few environment variables.

The modified RocksDB is completely compatible with official RocksDB and you don't even need to recompile your application.

## 2. Who Need This
- If you want to experience TerarkDB the quickest way.
- If you have an existing RocksDB application and don't want to change a single line of existing code.
- If you don't need more granular control of TerarkDB

## 3. Try TerarkDB
### 3.1. Compile Our Modified RocksDB
We have changed RocksDB a little bit to fit our algorithms:

[https://github.com/terark/rocksdb](https://github.com/terark/rocksdb), to compile `our RocksDB`, you need to clone [terark-zip-rocksdb](https://github.com/terark/terark-zip-rocksdb) and add `terark-zip-rocksdb/src` to `our RocksDB`'s include path, but `libterark-zip-rocksdb` is not need for compiling `our RocksDB`.

`Our RocksDB` is 100% binary compatible with `official RocksDB` which we merged(now [5.3.fb](https://github.com/facebook/rocksdb/tree/5.3.fb)).

If you have a modified RocksDB too, you can simply merge our version into yours and then re-compile it.

**Notice that, if you don't enable TerarkDB's features, it works the same as official RocksDB.**

### 3.2. Download Dependencies
TerarkDB depends on a few `so` libraries. We've packaged them into `terark-zip-rocksdb-trial-XXX.tgz`. You can download it here:

- terark-zip-rocksdb-trial-Linux-x86_64-g++-5.4-bmi2-1.tgz
<BR>bmi2-1 means this software can only run on intel-haswell or newer CPU
- terark-zip-rocksdb-trial-Linux-x86_64-g++-5.4-bmi2-0.tgz
<BR>bmi2-0 means this software can run on older CPU (but the CPU must support popcnt)
- [Download Links](http://www.terark.com/download/terarkdb/latest)

The downloaded package contains all dependencies you need as below:

```
$ ls -l pkg/terark-zip-rocksdb-trial-Linux-x86_64-g++-4.8-bmi2-1/lib
total 60552
lrwxrwxrwx. 1 wheel wheel       27 Feb 15 11:31 libterark-core-d.so -> libterark-core-g++-4.8-d.so
-rwxrwxr-x. 1 wheel wheel  6122760 Feb 15 11:31 libterark-core-g++-4.8-d.so
-rwxrwxr-x. 1 wheel wheel   974736 Feb 15 11:31 libterark-core-g++-4.8-r.so
lrwxrwxrwx. 1 wheel wheel       27 Feb 15 11:31 libterark-core-r.so -> libterark-core-g++-4.8-r.so
lrwxrwxrwx. 1 wheel wheel       26 Feb 15 11:31 libterark-fsa-d.so -> libterark-fsa-g++-4.8-d.so
-rwxrwxr-x. 1 wheel wheel 32263000 Feb 15 11:31 libterark-fsa-g++-4.8-d.so
-rwxrwxr-x. 1 wheel wheel  9206256 Feb 15 11:32 libterark-fsa-g++-4.8-r.so
lrwxrwxrwx. 1 wheel wheel       26 Feb 15 11:32 libterark-fsa-r.so -> libterark-fsa-g++-4.8-r.so
lrwxrwxrwx. 1 wheel wheel       26 Feb 15 11:31 libterark-zbs-d.so -> libterark-zbs-g++-4.8-d.so
-rwxrwxr-x. 1 wheel wheel  3792368 Feb 15 11:31 libterark-zbs-g++-4.8-d.so
-rwxrwxr-x. 1 wheel wheel   608784 Feb 15 11:32 libterark-zbs-g++-4.8-r.so
lrwxrwxrwx. 1 wheel wheel       26 Feb 15 11:32 libterark-zbs-r.so -> libterark-zbs-g++-4.8-r.so
lrwxrwxrwx. 1 wheel wheel       40 Feb 15 13:47 libterark-zip-rocksdb-trial-d.so -> libterark-zip-rocksdb-trial-g++-4.8-d.so
-rwxrwxr-x. 1 wheel wheel  4724184 Feb 15 13:47 libterark-zip-rocksdb-trial-g++-4.8-d.so
-rwxrwxr-x. 1 wheel wheel  4301744 Feb 15 13:47 libterark-zip-rocksdb-trial-g++-4.8-r.so
lrwxrwxrwx. 1 wheel wheel       40 Feb 15 13:47 libterark-zip-rocksdb-trial-r.so -> libterark-zip-rocksdb-trial-g++-4.8-r.so
```

**WARNING: In the trial version, we randomly discard 0.1% of all data during SSTable build, so you can run benchmark, but please do not use it in production. For production use, contact us to get a commercial license.**

### 3.3. Enable Terark Algorithms
If you don't enable Terark algorithms, the TerarkDB will works just like the official RocksDB, as we mentioned before.

To enable Terark algorithms, you need to set these environment variables:

```bash
env LD_LIBRARY_PATH=/path/to/terocks/lib:$LD_LIBRARY_PATH \
    LD_PRELOAD=libterark-zip-rocksdb-trial-r.so:libterark-core-r.so:libterark-fsa-r.so:libterark-zbs-r.so \
    TerarkZipTable_localTempDir=/path/to/some/temp/dir \
    TerarkZipTable_indexNestLevel=2 \
    TerarkZipTable_indexCacheRatio=0.005 \
    TerarkZipTable_smallTaskMemory=1G \
    TerarkZipTable_softZipWorkingMemLimit=16G \
    TerarkZipTable_hardZipWorkingMemLimit=32G \
    app_exe_file app_args...
```

For these variables only `LD_PRELOAD`, `TerarkZipTable_localTempDir` and `LD_LIBRARY_PATH ` are required. The rest of them could be left as default, it shall works good in most cases.

For more details, see [TerarkZipTableOptions](https://github.com/terark/terark-zip-rocksdb/blob/master/src/table/terark_zip_table.h#L17).

#### 3.3.1. Full List of Options
All options defined by env var have the prefix `TerarkZipTable_`. For example, for option `localTempDir`, the env variable name is `TerarkZipTable_localTempDir`.

**1) Options defined in class `TerarkZipTableOption`**

|type|env var `suffix` or<br/>TerarkZipTableOption::`member`|Default|
|----|-------|-----------------------|
|string|localTempDir|*|
|enum by<br/>string|entropyAlgo|"NoEntropy"|
|string|indexType|"IL_256"|
|int|checksumLevel|3|
|int|indexNestLevel|3|
|int|terarkZipMinLevel|0|
|bool|useSuffixArrayLocalMatch|false|
|bool|warmUpIndexOnOpen|true|
|bool|warmUpValueOnOpen|false|
|float|estimateCompressionRatio|0.2|
|float|sampleRatio|0.03|
|float|indexCacheRatio|0|
|int64|softZipWorkingMemLimit|16G|
|int64|hardZipWorkingMemLimit|32G|
|int64|smallTaskMemory|1.2G|

**2) Options defined in class `ColumnFamilyOptions`**

|type|env var `suffix` or<br/>ColumnFamilyOptions::`member`|Default|
|----|-------|-----------------------|
|enum by<br/>string|compaction_style|universal|
|int|num_levels|5|
|int64|write_buffer_size|1G|
|int|max_write_buffer_number|5|
|int64|target_file_size_base|1G|
|int|target_file_size_multiplier|5|

**3) Options defined in class `DBOptions`**

|type|env var `suffix` or <br/>DBOptions::`member`|Default|
|----|-------|-----------------------|
|int|base_background_compactions|3|
|int|max_background_compactions|5|
|int|max_background_flushes|3|
|int|max_subcompactions|1|

**4) Other options**

|type|env var full name|Default|
|----|-------|-----------------------|
|int|`TerarkDictZipBlobStore_zipThreads`|min(8, physical\_cpu\_num)|

- `TerarkDictZipBlobStore_zipThreads`
  - If this var is not `0`, TerarkDB's SST builder using a pipeline `read -> compress -> write` to do the compress, this pipeline is shared by all SSTs builder, this var is the thread num of `compress` stage in the `read -> compress -> write` pipeline.
  - If this var is larger than physical CPU number, it is reset to the physical CPU number.
  - If this var is `0`, TerarkDB will not use `pipeline`, and each SST's compression is running in the calling thread. 

### 3.4. Restart Your Application
That's it, now you can restart your application and try everything you want.


## 4. Background Knowledge
We implemented a `SSTable` of RocksDB, and named it as `TerarkZipTable`. With the environment variables in previous section, we can actually make RocksDB use our version of `SSTable`. All of our algorithms are packed into `TerarkZipTable` and don't impact existing RocksDB `SSTable`. You can use both side by side.


## 5. More
`TerarkZipTable` actually provides more granular control on TerarkDB. If you want to know more about it, you need to include our header files and that means you need to re-compile your application. In that case, please refer to [[Try TerarkDB With Full Features|Try TerarkDB With Full Features]]
