# Command Line Tools

We have a couple of command line tools for our users to experience our algorithms, with these convenient tools, you don't need to write any code.


## Downloads
You can download the package from [Terark Downloads](http://nark.cc/download/):
- terark-fsa_all-Linux-x86_64-g++-**VERSION**-bmi2-0.tgz
  - works on older machine
- terark-fsa_all-Linux-x86_64-g++-**VERSION**-bmi2-1.tgz
  - only works on intel-haswell or better CPUs

After you download the package and unpacked it, you will find these directories:

- root/bin
  - Command line tools
- root/lib
  - Libraries
- root/samples/bin
  - Examples and benchmark tools| 有一些示例和性能测试工具|
root/samples/src
  - Code examples

## Usage
*NOTE : We've named all the tools with a suffix of `.exe`, it works on Linux too, please ignore it*

|Tool Name|Description  |
-----|-----|
[nlt_build.exe](tools/bin/nlt_build.exe.md)|Terark 嵌套Trie树创建(针对 Key )，压缩后的文件可以通过 Terark 的专用 API 加载，并进行搜索<br>[terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb) 的索引(key)使用了该算法|
[zbs_build.exe](tools/bin/zbs_build.exe.md)|Terark 数据库全局压缩(针对 Value )，压缩后的文件可以通过 Terark 的专用 API 加载，并按记录ID随机提取每条记录。[terark-zip-rocksdb](https://github.com/Terark/terark-zip-rocksdb) 的 value 压缩使用了该算法|
[zbs_unzip.exe](tools/bin/zbs_unzip.exe.md)|全部解压(或定点提取)由 [zbs_build.exe](tools/bin/zbs_build.exe.md) 压缩的数据，也可用作 benchmark|
[fplcat.exe](tools/bin/fplcat.exe.md)|将多个文件打包在一起，以便使用 [zbs_build.exe](tools/bin/zbs_build.exe.md) 进行压缩，打包出来的文件传递给 [zbs_build.exe](tools/bin/zbs_build.exe.md) 时，需要指定 -B 参数|
|[adfa_build.exe](tools/bin/adfa_build.exe.md)|从输入的 Key 集合创建 ADFA(Acyclic DFA: 无环DFA)，输入文本文件，每行一个 Key，<br/>生成的 DFA 可以进行 Key 匹配（全匹配、前缀匹配），也可以通过[特殊的方式实现 Map 功能](http://nark.cc/p/?p=172)|
[ac_build.exe](tools/bin/ac_build.exe.md)|从文本形式的 Pattern 集合创建 AC 自动机，创建出来的 AC 自动机文件可以通过过 Terark 的专用 API 加载，并调用各种匹配函数<br/>输入的 Pattern 文件中，每行一个 Pattern，每个 Pattern 作为精确字符串匹配，单线程匹配性能可达每秒数百MB甚至上GB|
[regex_build.exe](tools/bin/regex_build.exe.md)|从正则表达式集合创建多正则自动机，创建出来的多正则自动机文件可以通过过 Terark 的专用 API 加载，并调用各种匹配函数<br/>因为是多正则匹配，功能比 AC 自动机要强得多，但匹配性能比 AC 自动机要低一些|
[pinyin_build.exe](tools/bin/pinyin_build.exe.md)|创建“根据拼音对汉字短语纠错”的自动机，demo 见 [nark.cc](http://nark.cc)<br/>生成的自动机可以通过 Terark 的专用 API 加载，并执行搜索和纠错|