# Partial Read on value data
We are planed to implement a fuse filesystem by rocksdb, this filesystem is optimized for large number of small files.

A filesystem has two kinds of data: `meta data` and `file data`.
* `meta data` includes file mode, file size, file update time, creation time, even last access time, ...
* `file data` is the file content, even for small files, `file data` is much larger than `meta data`.

The `key` of the DB should be full path name of a file, and the `value` is `meta data` and `file data`.
`meta data` is accessed more often than `file data`, so we need to store `meta data` and `file data` separately.

A straight forward way is to store `meta data` and `file data` in different column families, or add different prefix for file name as `key`. But these approaches both incurred space overhead, mainly for keys.

We proposed a new solution for this problem:
* `meta data` is stored with `file data` together, they are concatenated as DB's `value`
* Add support for read partial data of `value`, by using padding space of in `rocksdb::ReadOptions`, we can implement this feature with binary compatible to library ABI.

