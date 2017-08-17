## mmap and OS cache
I will not explain the detailed principle of mmap and OS cache, for reference, you can read [memory-faq](https://landley.net/writing/memory-faq.txt)

Here I tell you some notes:

1. When we calling `mmap` on a file, if (some of) the file contents(pages) is already in OS cache, these pages will bring into the mmap'ed area -- user app can access such area without page fault.
1. When we read a (file backed) `mmap` and triggered a `page fault`:
    * This page may be already in the OS cache, but has not registered to this `mmap`, this is called `soft page fault`, or `minor page fault`.
    * If this page is not in OS cache, it needs to be loaded from the backing file, this is called `hard page fault`, or `major page fault`
1. When a `major page fault` happening, OS needs to load the requested page.
    * In most cases, when a page is requested, pages following this page is likely to be requested soon after.
    * So the OS will perform read ahead: read some following pages together(linux will read ahead 31 pages, so a page fault will read total 32 pages by default).
1. Read ahead pages will only be loaded into OS cache, but **will not** be registered into the `requesting mmap`(just the requested page will be registered to `mmap`). Read ahead pages will be registered into `mmap` in a later `minor page fault`.
1. When `mmap` data is accessed randomly, read ahead is useless, and will greatly hurt the performance. So we need to do something for this situation, posix provided a solution for this issue, by calling `posix_madvise` with `POSIX_MADV_RANDOM` on the target memory area.
