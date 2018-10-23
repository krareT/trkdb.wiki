#!/usr/bin/bash

for file in "$@"; do
	perl wiki-to-md.pl "$file" > tmp
	mv -f tmp "$file"
done
