#!/bin/bash
# rows.sh <bin> <glob>: check verdicts of tests/origins/unsound rows (no ASan run)
B=$1; bad=0; all=0
for f in tests/origins/unsound/$2.yo; do all=$((all+1)); e=$(sed -n '1s,// expect: ,,p' $f); o=$(YO_MAIN_STACK_MB=4096 "$B" check "$f" --std-path ./std 2>&1); rc=$?; c=$(printf '%s\n' "$o" | grep -m1 -oE '^error\[E[0-9]+' | cut -c7-); [ $rc = 0 ] && c=accept
[ "$c" = "$e" ] || { bad=$((bad+1)); echo "FAIL $(basename $f) expected $e got $c $(printf '%s\n' "$o" | grep -m1 '^error' | cut -c1-240)"; }; done; echo "ROWS passed $((all-bad)) of $all, wrong $bad"
