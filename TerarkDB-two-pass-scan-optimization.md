# TerarkDB needs two-pass scan on input data

## trivial two-pass scan

## omit two-pass scan for small value

On some situation, number of (key,value) pair is very large, and the length of value is very small, e.g. MyRocks table index which produce many (key,value) pairs in which values are empty.

**recognize small value**
 speculative save value data

