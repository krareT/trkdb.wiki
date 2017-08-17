## mmap and OS cache
I will not explain the detailed principle of mmap and OS cache, for reference, you can read [memory-faq](https://landley.net/writing/memory-faq.txt)

Here I tell you some notes:

1. When you calling `mmap` on a file, if (some of) the file contents(pages) is already in OS cache, these pages will bring into the mmap'ed area -- user app can access such area without page fault.

2. When you read a (file backed) `mmap` and triggered a `page fault`:
    * This page may be already in the OS cache, but has not registered to this `mmap`, this is called `soft page fault`, or `minor page fault`.
    * If this page is not in OS cache, it needs to be loaded from the backing file

3. Read ahead: 