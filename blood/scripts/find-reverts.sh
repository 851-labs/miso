#!/bin/sh
# Prints the files that would go back to what main had before: sh scripts/find-reverts.sh BASE HEAD
#
# A merge that keeps only its own side makes the work of others disappear from main, and Git sees nothing wrong with it.
# Such a file is then exactly as it was before one of the last commits of main.
set -eu
RECENT_COMMITS=200
base=$1
head=$2
{
    git log "-$RECENT_COMMITS" --format= --raw --no-abbrev --no-renames --first-parent "$base" | sed 's/^/main /'
    git diff --raw --no-abbrev --no-renames "$base" "$head" | sed 's/^/own /'
} | awk -F '\t' '
    {
        split($1, a, " ")
        if (a[1] == "main") { if (a[4] !~ /^0+$/) before[a[4] "\t" $2] = 1 }
        else if ((a[5] "\t" $2) in before) print $2
    }'
