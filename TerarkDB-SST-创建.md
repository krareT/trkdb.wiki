## 背景
我们知道，KeyValue 数据库，就是通过搜索 Key 得到 Value 的数据库，所以 Key 需要索引，Value 不需要索引，并且，在绝大多数情况下，Key 的长度比 Value 的长度小得多。

TerarkDB 有两个核心概念：CO-Index 和 PA-Zip
* **CO-Index**: 即 **C**ompressed **O**rdered **Index**，把一个类型为 `ByteArray` 的 Key，映射到一个整数 ID，这个 ID 用来访问 PA-Zip 中相应的那条 Value。
* **PA-Zip**: **P**oint **A**ccessible **Zip**，可以看做是一个抽象的 `array<ByteArray>`，核心功能是把 ID 作为抽象数组的下标，去访问该抽象数组的元素，这些元素都是压缩存储的。

