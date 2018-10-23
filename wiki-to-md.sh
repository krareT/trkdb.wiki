#!/usr/bin/bash

dir=`dirname $0`
dir=`cd $dir; pwd`

for file in "$@"; do
	perl $dir/wiki-to-md.pl "$file" > tmp
	mv -f tmp "$file"
done
