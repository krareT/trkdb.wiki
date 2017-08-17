mmap 和 操作系统 cache

我这里不会介绍 mmap 和操作系统的的原理等背景知识，这些背景知识你可以参考[memory-faq](https://landley.net/writing/memory-faq.txt)。

这里只讲几个注意事项（这里不考虑因写保护等问题产生的 page fault）：
1. 当我们在一个文件上调用 `mmap` 时，如果这个文件的（一些）内容已经在操作系统的 page cache 中了，那么这些 page 会直接映射到这个 `mmap` 空间中，也就是说，访问这些 page 时不会产生 page fault。

1. 如果我们访问（基于文件的） mmap 的内存时触发了一个 page fault 。
    * 这个 page 可能已经在操作系统缓存中了，但是还没有注册（关联）到这个 mmap 中，这叫做 `soft page fault` 或者 `minor page fault`。
    * 如果这个 page 不在操作系统缓存中，它就需要从文件中读进来，这叫做 `hard page fault` 或者 `major page fault`。
1. 当一个 `major page fault` 发生时，操作系统需要加载这个 page。
    * 在大多数情况下，如果我们访问一个 page，紧邻这个 page 的后面一些 page 也大概率会很快就被访问。
    * 所以操作系统会执行 read ahead（前向预读，有些操作系统还会执行 read behind，即后向预读），对于 linux，默认会前向预读 31 个 page，再加上那个 page 本身，相当于一次 `major page fault` 会载入 32 个 page。
1. 前向预读的那些 page 只会放入操作系统 cache，不会放入引发这个前向预读的 `mmap`，只有被用户层访问到的那个 page 才会放入 `mmap`。预读的这些 page 只有在后来的 `minor page fault` 中才会放入 `mmap`。
1. 当我们对 `mmap` 的数据进行`随机访问`时，read ahead 毫无用处，并且还
1. When `mmap` data is accessed randomly, read ahead is useless, and will greatly hurt the performance. So we need to do something for this situation, posix provided a solution for this issue: by calling `posix_madvise` with `POSIX_MADV_RANDOM` on the target memory area.
    * We had encountered this issue: when random read terarkdb on fast SSD with insufficient memory without `POSIX_MADV_RANDOM`, `mmap` generated lots of major page faults, SSD bandwith(5GB+/sec) was exhausted, and memory usage of terarkdb process was stay very low! The (useless) read ahead pages were not registered to terarkdb's `mmap`, even the low frequent accessed pages were evicted out, the process memory usage dropped down and the performance dropped down further more.

## cgroup memory limit
In [cgroup doc](https://www.kernel.org/doc/Documentation/cgroup-v1/memory.txt), it says:
```
2.3 Shared Page Accounting

Shared pages are accounted on the basis of the first touch approach. The
cgroup that first touches a page is accounted for the page. The principle
behind this approach is that a cgroup that aggressively uses a shared
page will eventually get charged for it (once it is uncharged from
the cgroup that brought it in -- this will happen on memory pressure).
```

This means that, if we access a file by `read`(read existing file) or `write`(write new file) system call, and `mmap` this file later, we can bypass the cgroup memory limit! This is because pages of the file content was bring into OS cache by `read` or `write` system call, and later `mmap` for these pages will not charged by cgroup. Thus the process memory will be much larger than cgroup memory limit(we can see process memory by `top` or any other commands).
