## Background
We know, for a (Key, Value) store, in most cases, key length is much smaller than value length, and key index is required to search values by keys.

A core concept of TerarkDB is [CO-Index] and [PA-Zip]. For speed and memory usage, in SST building, we put all key data of CO-Index in memory, and just put critical data(dictionary) of PA-Zip in memory, this is the basic memory control(Memory control 1).

## TerarkDB needs two-pass scan on input data
During SST building, RocksDB iterate the input and send each item by `SSTBuilder.Add(Key,Value)`, when finishing a SST, `SSTBuilder.Finish()` will be called. That is to say: the input sequence can only be read once(one pass)! 

To read the input sequence again(second-pass scan), we need some extra work to do. At the beginning, we write input sequence to a temporary file in the first-pass scan, to read the input sequence second-pass(in `SSTBuilder.Finish()`), we just read the temporary file. Accurately, the second pass scan is just need to scan the `value` part, so the temporary file for second pass scan just contains `value`.

## Memory control 2
We always write key data to file during first pass scan, this file will be read into memory when the index building is scheduled:
* If configured memory is sufficient, the index building will be executed at once.
* Else the index building will be `delayed(by queuing)` until memory is sufficient.

## Trivial two-pass scan without temporary file
Writing value sequence to temporary file works, but requires disk/SSD space, when output SST is large, the temporary space usage is larger. This issue is much more serious to us, because our SST file is much larger(in GB) than RocksDB's native SST(in MB), this is unacceptable!

In RocksDB world, there is no idea... We need to hack RocksDB, reading and hacking RocksDB is full of pain... Then we got the solution: create a dedicated iterator to perform the second-pass scan, this iterator is a deep clone of native RocksDB's first-pass scan iterator, all helper objects(`Merger`, `CompactionFilter`, `RangeDelAggregator`...) must be cloned altogether!

## Ideal concurrent execute first & second pass scan
If memory is sufficient, first & second pass scan can be executed in a pipeline manner, iterator1 for first pass scan, iterator2 for second pass scan, and iterator2 is after iterator1.

But this solution can only be realized in an ideal world, RocksDB has a customizable/plugin-able `CompactionFilter`, which may destroy the ideal world.

## Omit two-pass scan for small value
On some situation, number of (key,value) pair is very large, and the length of value is very small, e.g. MyRocks table index which produce many (key,value) pairs in which values are empty.

So, first we need to define "`small values`", this is simple: if the average value length is less than the average key length, we say these values are "small values".

The next job is to recognize small value!

### Recognize small values
To recognize small values, the straight forward way is to scan all (key,value) pairs and compute the average length. But our goal is to omit the second-pass scan:
* If only compute lengths in first-pass scan, the second-pass scan is still required.
* If we write all values to file in first-pass scan, the space usage is too large.

How should we do? This problem had not taken our much time -- As long as we realized this problem, the solution will be near us...

**Speculatively writing value data**:
At the beginning of first-pass scan, we write the values along with the keys, until the accumulate values length is up to a configured size(such as 50MB) and the scanned average value length is larger than key length.

A very simple strategy, but it is very efficient!

## The rest tasks
We need to change/add some RocksDB code to provide a mechanic to support the second-pass omition in SST building.