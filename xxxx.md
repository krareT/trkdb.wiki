Sorry our detailed test info is late.

We have re-run the test and collected the result as below:

## Test environment & test data
1. MyRocks version is
[fb-prod201704](https://github.com/facebook/mysql-5.6/releases/tag/fb-prod201704)([26adcc9](https://github.com/facebook/mysql-5.6/commit/26adcc937bba98083e204b98d03d0a3171e19f64)).

When we test with `rocksdb_commit_in_the_middle=off`, we hit an [outdated
bug](https://github.com/facebook/rocksdb/commit/0454f781c262f8134f6d976295a3290f02724197#diff-bc795d3fc2b9ba800f942015dfdea665R202)
about wrong using of vector::reserve, we hotfixed the bug on this version, the result is based on the fixed code.

2. `my.conf` for innodb
```
[mysqld]
character-set-server  = utf8
collation-server      = utf8_bin
performance_schema    = off
default-storage-engine = INNODB
innodb_buffer_pool_size = 16G
innodb_buffer_pool_instances = 1
innodb_flush_log_at_trx_commit=2 # this conf is set by demand
# dir configs...
```
3. `my.conf` for rocksdb
```
[mysqld]
character-set-server = utf8
collation-server     = utf8_bin
rocksdb
default-storage-engine=rocksdb
skip-innodb
default-tmp-storage-engine = MyISAM
rocksdb_default_cf_options = write_buffer_size=20g
rocksdb_bulk_load_size          = 1000
rocksdb_commit_in_the_middle    = ON # this conf is set by demand
rocksdb_flush_log_at_trx_commit = 1  # this conf is set by demand
# dir configs...
```
4. simulation data gen: `data-gen.py`
```python
#!/usr/bin/python3
import random
import time
ap = 10000
t = time.time()
def get_str(dic):
    global t
    global ap
    s = str(int(t)) + str(ap) + '_sh' + dic[random.randint(0, 999)]
    delimiter = ', '
    g = lambda r : '0' if r < 0.3 \
              else '1' if r < 0.6 \
              else '2' if r < 0.95 \
              else '120' if r < 0.98 \
              else '130'
    for i in range(4):
        r= random.random()
        s += delimiter + g(r)
    ap += 1
    return s
def generate(n):
    dic = {}
    for i in range(0, 1000):
        dic[i] = str(random.randint(10000, 99999))
    for i in range(1, n):
        print get_str(dic)
if __name__ == "__main__":
    generate(70000000)
```

## Test result
We wrote `data-gen.py` to generate simulate data: 70,000,000 items with total 2.37 GB.

`innodb` result is copyed in each table for compare with `rocksdb`:

1. `rocksdb_commit_in_the_middle = on` and `rocksdb_bulk_load_size = 1000`

|**fsync** |innodb|rocksdb|
----------|------|-------
|**on**   |381.5 sec|419.3 sec|
|**off**  |383.7 sec|185.8 sec|

2. `rocksdb_commit_in_the_middle = off`

|**fsync** |innodb|rocksdb|
-----------|------|--------
|**on**   |381.5 sec|431.4 sec|
|**off**  |383.7 sec|426.6 sec|

## Top functions are similar what ever fsync is.

1. rocksdb
```
 9.63%  my-oneconnectio  mysqld               [.] READ_INFO::read_field
 8.74%  my-oneconnectio  libc-2.17.so         [.] __memcmp_sse4_1
 7.61%  my-oneconnectio  mysqld               [.] rocksdb::SkipList<rocksdb::WriteBatchIndexEntry*, rocksdb::WriteBatchEntryComparator<true> const&>::FindGreaterOrEqual
 6.33%  my-oneconnectio  mysqld               [.] myrocks::Rdb_pk_comparator::Compare
 4.20%  rocksdb:bg0      mysqld               [.] snappy::internal::CompressFragment
 3.34%  my-oneconnectio  mysqld               [.] my_strnxfrm_unicode
 3.02%  my-oneconnectio  mysqld               [.] rocksdb::MemTable::KeyComparator::operator()
 2.77%  my-oneconnectio  mysqld               [.] rocksdb::InlineSkipList<rocksdb::MemTableRep::KeyComparator const&>::Insert<false>
 2.38%  my-oneconnectio  mysqld               [.] rocksdb::crc32c::ExtendImpl<&rocksdb::crc32c::Slow_CRC32>
 2.22%  my-oneconnectio  mysqld               [.] rocksdb::InternalKeyComparator::Compare
 2.09%  my-oneconnectio  mysqld               [.] mysql_load
 1.93%  my-oneconnectio  mysqld               [.] myrocks::Rdb_key_def::pack_with_varchar_space_pad
```
2. innodb
```
10.19%  mysqld   mysqld              [.] rec_get_offsets_func
 8.28%  mysqld   mysqld              [.] my_strnncollsp_mb_bin
 6.90%  mysqld   mysqld              [.] buf_page_get_gen
 6.73%  mysqld   mysqld              [.] page_cur_search_with_match
 6.22%  mysqld   mysqld              [.] cmp_dtuple_rec_with_match_low
 5.59%  mysqld   mysqld              [.] READ_INFO::read_field
 4.71%  mysqld   mysqld              [.] log_group_write_buf
 4.62%  mysqld   mysqld              [.] buf_calc_page_new_checksum
 2.32%  mysqld   mysqld              [.] innobase_mysql_cmp
 2.31%  mysqld   mysqld              [.] cmp_whole_field
```
## Conclusion
1. The slowness is caused by fsync, when fsync = 0, rocksdb is faster than innodb.
2. `rocksdb_commit_in_the_middle = on` can enhance performance.

