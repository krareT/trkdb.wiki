# FAQ

## 1. How is TerarkDB related with RocksDB?
TerarkDB implemented a SSTable with Terark’s algorithms and data structures, and gains much better random read performance and much better compression ratio.

## 2. Does TerarkDB change RocksDB code?
Yes, TerarkDB changed a little bit of RocksDB code, in two ways:
- Add a two-pass scan to reduce disk/ssd usage during SSTable building.
- Add TerarkDB config by environment var support (user can replace official `librocksdb.so` by TerarkDB’s `librocksdb.so` and set env var to enable TerarkDB’s SSTable).

## 3. How is TerarkDB compatible with RocksDB?
TerarkDB doesn’t change any user API of RocksDB, from the user’s perspective TerarkDB is 100% compatible with RocksDB.

## 4. How is TerarkDB compatible with MongoDB and MySQL?
TerarkDB is compatible with MongoDB and MySQL through MyRocks and MongoRocks.

## 5. Since the core algorithm of TerarkDB is proprietary, how to be compliant with MongoDB’s AGPL license?
All Terark code related to MongoDB is open sourced. And the core of TerarkDB is a plug-in for RocksDB, so it is not directly applied into MongoDB -- it is loaded as a dynamic library, and TerarkDB is compliant with RocksDB’s license.

## 6. How much memory is needed during compression?

- For key, the peak memory is about total_key_length * 1.3 during compression.
- For value, the memory usage is about input_size*18%, and never exceeds 12G during compression.

## 7. Why use universal compaction, instead of level compaction?
Level compaction has larger write amplification, with slower compression speed and lower compression ratio.

## 8. TerarkDB is faster in random read and smaller in compressed data size, but what is the trade-off?
The compression speed is slower, and use more memory during compression. This does not impact instant writes. Single thread compression speed is about 15~50 MB/s, so multiple threads are used for compression.

## 9. What is the lock mechanism? Will TerarkDB lock the whole SSTable during the compression?
TerarkDB has nothing to do with lock, SSTable in RocksDB itself is read-only after compaction, and write-only during compaction. So we did not make any changes about locking.

## 10. What happens if a huge SSTable needs to be compressed? (e.g. more than 5TB)
RocksDB’s SStable will not be that large. TerarkDB supports data of huge size like that, but each SSTable is not necessarily that large, normally a single SSTable is hundreds of GB at most.

## 11. What is the random and sequantial read speed?
It depends on the data set.

On TPC-H lineitem data (row len 615, key len 23, text field length 512), for a single thread:

- For key, ~10MB/s on Xeon 2630 v3, up to ~80MB/s on a different data set.
- For value, ~500 MB/s on Xeon 2630 v3, up to ~7GB/s on a different data set.

## 12. What is the compression (write) speed?
It depends on the data set.

On TPC-H lineitem data (row len 615, key len 23, text field length 512), for a single thread:

- For key, ~9MB/s on Xeon 2630 v3, up to ~90MB/s on a different data set.
- For value, ~40 MB/s on Xeon 2630 v3, up to ~120MB/s on a different data set.

## 13. What is the compression ratio?
It depends on the data set.

On wikipedia data, all english text of ~109G, is compressed into ~23G.

On TPC-H lineitem of ~550G, keys are ~22G, values are ~528G. Average row len is 615 bytes, in which key is 23 bytes, value is 592 bytes, in which the configurable text field is 512 bytes:

- All keys compressed into ~5.3G.
- All value compressed into ~24G.
 
## 14. How does the length of key/value impact the compression ratio?
- For key, < 80 Bytes will be best fit, and of course >80 Bytes still works.
- For Value, < 30KB and > 50 Bytes will be best fit, and it works for other length too.
