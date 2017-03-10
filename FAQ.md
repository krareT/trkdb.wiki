# FAQ

## What are the main differences between TerarkDB's algorithms and RocksDB's algorithms?
RocksDB uses LSM for indexing while TerarkDB uses our own Nested Succinct Trie, and TerarkDB doesn't need block compression.

## Do you have transaction support and how does it work?
Since TerarkDB is a fork of RocksDB and only changes the algorithm layer of RocksDB, we support everything that RocksDB supports.

## Do you have any successful user? 
China's biggest cloud service provider, *Alibaba Cloud*, is our customer.

