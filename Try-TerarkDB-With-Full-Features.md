# Try TerarkDB With Full Features

**Warning: Without a license, `libterark-zip-rocksdb` is running on trial mode, it will expire after one month, DO NOT use it in production. For production use, please contact us to get a commercial license.**


## 1. Introduction
`TerarkZipTable` is a SSTable(Static Sorted Table) implementation of RocksDB.


## 2. Who Need This
- People who need more granular control on `SSTable` (Requires code changes in your application).
- People who want to know more details about `TerarkZipTable` (Our implementation of `SSTable`).

*NOTE : If you just want to experience `TerarkDB` without code changes of your application, please refer to [[Try TerarkDB With Minimal Effort]]*


## 3. Download the precompiled package
- terark-zip-rocksdb-Linux-x86\_64-g++-5.4-`bmi2-1`.tgz
  <BR>`bmi2-1` means this software can only run on intel-haswell or newer CPU
- terark-zip-rocksdb-Linux-x86\_64-g++-5.4-`bmi2-0`.tgz
  <BR>`bmi2-0` means this software can run on older CPU(but the CPU must support popcnt & SSE4.2)
- [Downloads](http://www.terark.com/download/terarkdb/latest)

## 4. Our Modified RocksDB
### 4.1. Compile
We [changed RocksDB](https://github.com/terark/rocksdb) a little bit to fit our algorithms, to compile [our RocksDB](https://github.com/terark/rocksdb), you need to clone [terark-zip-rocksdb](https://github.com/terark/terark-zip-rocksdb) and add `terark-zip-rocksdb/src` to `our RocksDB`'s include path, but `libterark-zip-rocksdb` is not need for compiling `our RocksDB`.

`Our RocksDB` is 100% binary compatible with `official RocksDB` which we merged(now [5.3.fb](https://github.com/facebook/rocksdb/tree/5.3.fb)).

If you have a modified RocksDB too, you can simply merge our version into yours and then re-compile it.

**Notice that, if you don't enable TerarkDB's features, it works the same as official RocksDB.**

### RocksDB utility tools for TerarkDB (terark-zip-rocksdb)

In this RocksDB fork, we add some extra options to use TerarkDB, e.g.:

|Utility|TerarkDB option|
|-------|--------------|
|ldb|`--use_terarkdb=1`|

### 4.1. Restrictions

- User comparator is not supported, you should encode your keys byte lexical order
- `EnvOptions::use_mmap_reads` must be `true`, can be set by `DBOptions::allow_mmap_reads`
- Without a license, `libterark-zip-rocksdb` is running on trial mode, it will expire after one month, DO NOT use it in production. For production use, please [contact us](mailto:contact@terark.com) to get a commercial license.


## 5. Cautions & Notes
- If calling `rocksdb::DB::Open()` with column families, you must set `table_factory` for each `ColumnFamilyDescriptor`
```
  // Caution: This Open overload, must set column_families[i].options.table_factory
  //
  // You may pass an rocksdb::Option object as db_options, this db_options.table_factory
  // is NOT what we want!
  //
  static Status Open(const DBOptions& db_options, const std::string& name,
                     const std::vector<ColumnFamilyDescriptor>& column_families,
                     std::vector<ColumnFamilyHandle*>* handles, DB** dbptr);
```

## 6. Using TerarkZipTable

### 6.1. Now just for C++

- Compile flags
```makefile
CXXFLAGS += -I/path/to/terark-zip-rocksdb/src
```
- Linker flags
```makefile
LDFLAGS += -L/path/to/terark-zip-rocksdb-lib
LDFLAGS += -lterark-zip-rocksdb-r
LDFLAGS += -lterark-zbs-r -lterark-fsa-r -lterark-core-r
```

- C++ code

```c++
#include <table/terark_zip_table.h>
/// other includes...

  ///....
  TerarkZipTableOptions opt;

  /// TerarkZipTable needs to create temp files during compression
  opt.localTempDir = "/path/to/some/temp/dir"; // default is "/tmp"

  /// 0 : check sum nothing
  /// 1 : check sum meta data and index, check on file load
  /// 2 : check sum all data, not check on file load, checksum is for
  ///     each record, this incurs 4 bytes overhead for each record
  /// 3 : check sum all data with one checksum value, not checksum each record,
  ///     if checksum doesn't match, load will fail
  opt.checksumLevel = 3; // default 1

  ///    < 0 : only last level using terarkZip
  ///          this is equivalent to terarkZipMinLevel == num_levels-1
  /// others : use terarkZip when curlevel >= terarkZipMinLevel
  ///          this includes the two special cases:
  ///                   == 0 : all levels using terarkZip
  ///          >= num_levels : all levels using fallback TableFactory
  /// it shown that set terarkZipMinLevel = 0 is the best choice
  /// if mixed with rocksdb's native SST, those SSTs may using too much
  /// memory & SSD, which degrades the performance
  opt.terarkZipMinLevel = 0; // default

  /// optional
  opt.softZipWorkingMemLimit = 16ull << 30; // default
  opt.hardZipWorkingMemLimit = 32ull << 30; // default

  /// to let rocksdb compaction algo know the estimate SST file size
  opt.estimateCompressionRatio = 0.2;

  /// the global dictionary size over all value size
  opt.sampleRatio = 0.03;
 
  /// other opt are tricky, just use default

  /// rocksdb options when using terark-zip-rocksdb:

  /// fallback can be NULL
  auto fallback = NewBlockBasedTableFactory(); // or NewAdaptiveTableFactory();
  auto factory = NewTerarkZipTableFactory(opt, fallback);
  options.table_factory.reset(factory);

  /// terark-zip use mmap
  options.allow_mmap_reads = true;

  /// universal compaction reduce write amplification and is more friendly for
  /// large SST file, terark SST is better on larger SST file.
  /// although universal compaction needs 2x SSD space on worst case, but
  /// with terark-zip's high compression, the used SSD space is much smaller
  /// than rocksdb's block compression schema
  options.compaction_style = rocksdb::kCompactionStyleUniversal;

  /// larger MemTable yield larger level0 SST file
  /// larger SST file make terark-zip better
  options.write_buffer_size     =  1ull << 30; // 1G
  options.target_file_size_base =  1ull << 30; // 1G

  /// single sst file size on greater levels should be larger
  /// sstfile_size(level[n+1]) = sstfile_size(level[n]) * target_file_size_multiplier
  options.target_file_size_multiplier = 2; // can be larger, such as 3,5,10

  /// turn off rocksdb write slowdown, optional. If write slowdown is enabled
  /// and write was really slow down, you may doubt that terark-zip caused it
  options.level0_slowdown_writes_trigger = INT_MAX;
  options.level0_stop_writes_trigger = INT_MAX;
  options.soft_pending_compaction_bytes_limit = 0;
  options.hard_pending_compaction_bytes_limit = 0;
```
