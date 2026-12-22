#!/bin/bash
# run.sh <bin> <shard>/<n>: one line per probe whose verdict is not its name's (.ok / .rej); last line counts.
# rejected = an error line at column 0. NOT the exit code: inside a project `yo check` also fails for "has no written spec".
I=" $(tr "\n" " " < tmp-probes/invalid.txt) "; B=$1; i=${2%/*}; n=${2#*/}; k=0; bad=0; all=0
for f in tmp-probes/probes/*.yo; do k=$((k+1)); [ $((k % n)) = "$i" ] || continue; all=$((all+1)); b=$(basename $f .yo); e=${b##*.}
o=$(YO_MAIN_STACK_MB=4096 "$B" check "$f" --std-path ./std 2>&1); rc=$?; v=ok; printf '%s\n' "$o" | grep -q '^error' && v=rej; [ $rc -gt 1 ] && v=crash$rc
printf '%s\n' "$o" | grep -q 'evaluator OK' || v=noresult
case "$I" in *" $b "*) echo "-- $b $v (refused by the baseline too)"; continue;; esac
[ "$v" = "$e" ] || { bad=$((bad+1)); echo "** $b $v $(printf '%s\n' "$o" | grep -m1 '^error' | cut -c1-260)"; }
[ -n "$V" ] && echo "$b $v $(printf '%s\n' "$o" | grep -m1 -oE '^error(\[E[0-9]+\])?')" >> "$V"; done; echo "PROBES passed $((all-bad)) of $all, wrong $bad"
