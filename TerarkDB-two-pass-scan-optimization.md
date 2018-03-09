# TerarkDB needs two-pass scan on input data

We always write key data to file during first pass scan, this file will be read into memory when the index building is scheduled:
* If configured memory is sufficient, the index building will be executed at once.
* Else the index building will be delayed(by queuing) until memory is sufficient.

## Trivial two-pass scan
Initially, the values are assumed to be much longer than keys, so if we also write the values to file, the temporary disk/SSD space will greatly increased, this is not acceptable! The result is we never write the values to file, instead, a second-pass scan is execute to read the values.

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

How should we do? This problem had not taken our much time. As long as we realized this problem, the solution will be near us...

**Speculatively writing value data**:
At the beginning of first-pass scan, we write the values along with the keys, until the accumulate values length is up to a configured size(such as 50MB) and the scanned average value length is less than key length.

A very simple strategy, but it is very efficient!

## The rest tasks
We need to change/add some RocksDB code to provide a mechanics to support the second-pass omition in SST building.