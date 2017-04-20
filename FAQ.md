# FAQ

## 1. How is TerarkDB related with RocksDB?
TerarkDB implemented a SSTable with Terark’s algorithms and data structures, and gains much better random read performance and much better compression ratio.

## 2. Does TerarkDB change RocksDB code?
Yes, TerarkDB changed a little bit of RocksDB code:
- Add two-pass scan capability to reduce disk/ssd usage during Terark SSTable building(This does not impact existing SSTables).
- Add TerarkDB config by environment var(users can replace official librocksdb.so by TerarkDB’s librocksdb.so and set env var to enable TerarkDB’s SSTable).

## 3. How is TerarkDB compatible with RocksDB?
TerarkDB doesn’t change any user API of RocksDB, from the user’s perspective TerarkDB is 100% compatible with RocksDB, this compatibility is on ABI level, user applications even need not to recompile.

## 4. How is TerarkDB compatible with MongoDB and MySQL?
TerarkDB is compatible with MongoDB and MySQL through MyRocks and MongoRocks.

## 5. Since the core algorithm of TerarkDB is proprietary, how to be compliant with MongoDB’s AGPL license?
- All Terark code related to MongoDB is open source (MongoDB itself and MongoRocks), these do not use any TerarkDB code or API.
- The core of TerarkDB is a plug-in for RocksDB, so it is not directly applied into MongoDB -- it is loaded as a dynamic library for librocksdb.so, and TerarkDB is compliant with RocksDB’s license.

## 6. How much memory is needed during compression?
- For key, the peak memory is about total_key_length * 1.3 during compression.
- For value, the memory usage is about input_size*18%, and never exceeds 12G during compression.

To give you an example, to compress 2TB of data, in which "keys" are 30GB:
- TerarkDB would need ~39GB of RAM to compress the keys (into index).
- TerarkDB would need ~12GB of RAM to compress the values.
- Key compressing and Value compressing can be in parallel if the memory is sufficient, and in serial if the memory is not sufficient.

## 7. Why use universal compaction, instead of level compaction?
Level compaction has larger write amplification, resulting slower compression speed and shorter SSD lifetime.

## 8. TerarkDB is faster in random read and smaller in compressed data size, but what is the trade-off?
The compression speed is slower, and use more memory during compression. This does not impact instant writes. SINGLE thread compression speed is about 15~50 MB/s, so multiple threads are used for compression.

## 9. What is the lock mechanism? Will TerarkDB lock the whole SSTable during the compression?
TerarkDB has nothing to do with lock, SSTable in RocksDB itself is read-only after compaction, and write-only during compaction. So we did not make any change on locking.

## 10. What happens if a huge SSTable needs to be compressed? (e.g. more than 5TB)
RocksDB’s SStable will not be that large. 

TerarkDB supports data of huge size like that, but each SSTable is not necessarily that large, a single SSTable is hundreds of GB at most.

## 11. What is the max size of a single SSTable?
It depends, usually the max number of keys in an SSTable can not exceed 1.5 billions, and the total length of all keys can be much larger(practically 30GB should be safe). 

For values, the total length of compressed values can not exceeds 128PB(practically this limit will never be hit), the number of values is the same as the number of keys.

People will unlikely to generate such large single SSTable and hit the limit, and TerarkDB will finish such large SSTable and create a new SSTable.

## 12. What is the random and sequential read speed?
It depends on the data set and memory limit.

On TPC-H lineitem data with unlimited memory (row len 615 bytes, key len 23 bytes, text field length 512 bytes), for a SINGLE thread:

- For key, ~10MB/s on Xeon 2630 v3, up to ~80MB/s on a different data set.
- For value, ~500 MB/s on Xeon 2630 v3, up to ~7GB/s on a different data set.

As a general rule, below showing the magnitude of performance:
- When Memory is <strong>slightly</strong> limited
<table>
<tr>
<th colspan="2">
Memory is <strong>slightly</strong> limited
</th>
<th>
Speed
</th>
<th colspan="2">
Description
</th>
</tr>
<tr>
  <th rowspan="2">TerarkDB</th>
  <td>sequential read</td>
  <td align="right">150</td>
  <td rowspan="2">all data exactly in memory<br/>no page cache miss</td>
  <td>CPU Cache & TLB miss is <strong>medium</strong></td>
</tr>
<tr>
  <td>random read</td>
  <td align="right">100</td>
  <td>CPU Cache & TLB miss is <strong>heavy</strong></td>
</tr>
<tr>
  <th rowspan="2">Other DB</th>
  <td>sequential read</td>
  <td align="right">1000</td>
  <td colspan="2">hot data always fit in cache</td>
</tr>
<tr>
  <td>random read</td>
  <td align="right">1</td>
  <td colspan="2">no hot data, heavy cache miss</td>
</tr>
</table>

- When Memory is <strong>extremely</strong> limited

<table>
<tr>
<th colspan="2">
Memory is <strong>extremely</strong> limited
</th>
<th>
Speed
</th>
<th>
Description
</th>
</tr>
<tr>
  <th rowspan="2">TerarkDB</th>
  <td>sequential read</td>
  <td align="right">100</td>
  <td>hot data always fit in cache</td>
</tr>
<tr>
  <td>random read</td>
  <td align="right">10</td>
  <td>no hot data, heavy cache miss</td>
</tr>
<tr>
  <th rowspan="2">Other DB</th>
  <td>sequential read</td>
  <td align="right">1000</td>
  <td>hot data always fit in cache</td>
</tr>
<tr>
  <td>random read</td>
  <td align="right">1</td>
  <td>no hot data, <strong>very</strong> heavy cache miss</td>
</tr>
</table>


With same memory, all (compressed) data can fit into memory by TerarkDB, and can not fit into memory by other DBs.<br/>



## 13. What is the compression (write) speed?
It depends on the data set.

On TPC-H lineitem data (row len 615 bytes, key len 23 bytes, text field length 512 bytes), for a SINGLE thread:

- For key, ~9MB/s on Xeon 2630 v3, up to ~90MB/s on a different data set.
- For value, ~40 MB/s on Xeon 2630 v3, up to ~120MB/s on a different data set.

## 14. What is the compression ratio?
It depends on the data set.

On wikipedia data, all english text of ~109G, is compressed into ~23G.

On TPC-H lineitem of ~550G, keys are ~22G, values are ~528G. Average row len is 615 bytes, in which key is 23 bytes, value is 592 bytes, in which the configurable text field is 512 bytes:

- All keys are compressed into ~5.3G.
- All values are compressed into ~24G. (So the SSTable size is 29.3G)
 
## 15. How does the length of key/value impact the compression ratio?
- For key, < 80 bytes will be best fit, and of course >80 Bytes still works.
- For value, between 50 bytes and 30KB will be best fit, and it works for other length too.
