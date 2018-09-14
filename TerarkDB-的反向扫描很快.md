按照我们的设计哲学，至少在软件层面，反向扫描没有理由比正向扫描更慢。然而，这个被我们认为是自然而然的事情，却被很多主流的数据库认为是极难实现，甚至不可能实现的。于是，他们发明了一种叫做 `降序索引` 的东西：

| 数据库 | 降序索引（或其变形） |
|--------|--------------------|
|MySQL 8.0| [Descending Index](https://www.percona.com/blog/2016/10/20/mysql-8-0-descending-indexes-can-speedup-your-queries/)|
| MyRocks (MySQL + RocksDB) | [Reverse Column Family](https://github.com/facebook/mysql-5.6/wiki/Schema-Design) |
| PostgreSQL | [Descending Index](https://www.enterprisedb.com/blog/creating-descending-indexes) |
| MongoDB | [direction-of-index](https://stackoverflow.com/questions/10329104/why-does-direction-of-index-matter-in-mongodb) |
| hbase | [Reverse Scan](https://issues.apache.org/jira/browse/HBASE-4811)|