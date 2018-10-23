#!/usr/bin/perl

sub replace_link_1 {
	my $name = $_[0];
	my $link = $name;
   	$link =~ s/ /-/g;
	return "\[${name}\](${link}.md)";
}
sub replace_link_2 {
	my $name = $_[0];
	my $link = $_[1];
   	$link =~ s/ /-/g;
	return "\[${name}\](${link}.md)";
}

while (<>) {
	s/\[\[\s*(.*?)\s*\|\s*(.*?)\s*\]\]/replace_link_2($1,$2)/ge;
	s/\[\[\s*(.*?)\s*\]\]/replace_link_1($1)/ge;
	print;
}

