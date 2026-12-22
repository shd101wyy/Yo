#!/bin/bash
# tests.sh <bin> <i>/<n>: yo test of each file of tests.txt in the shard; prints the failing ones
B=$1; i=${2%/*}; n=${2#*/}; k=0; bad=0; all=0
while read -r f; do k=$((k+1)); [ $((k % n)) = "$i" ] || continue; all=$((all+1)); o=$("$B" test "./$f" --parallel 1 --std-path ./std 2>&1 < /dev/null); rc=$?
[ $rc = 0 ] || { bad=$((bad+1)); echo "FAIL $f rc=$rc $(printf '%s\n' "$o" | grep -m1 -E 'error' | cut -c1-240)"; }; done < tmp-probes/tests.txt; echo "TESTFILES passed $((all-bad)) of $all, failed $bad"; [ $bad = 0 ]
