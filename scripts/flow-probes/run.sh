#!/usr/bin/env bash
# YO=<binary> bash scripts/flow-probes/run.sh : what a check says of each probe, and what the accepted ones do under ASan.
O=$(mktemp -d)
for f in scripts/flow-probes/*.yo; do n=$(basename $f .yo); [ $n = lib ] && continue
  if $YO check $f --std-path ./std > $O/$n.log 2>&1; then v=accept
    if $YO compile $f --std-path ./std --optimize 1 --sanitize address --cc clang -o $O/$n > $O/$n.c.log 2>&1; then ASAN_OPTIONS=detect_leaks=0 $O/$n > $O/$n.run 2>&1; r=$?; v="accept, run rc=$r $(grep -am1 -oE 'heap-use-after-free|stack-use-after-[a-z]*|SEGV' $O/$n.run)"; else v="accept, COMPILE-FAIL $(grep -m1 -a error $O/$n.c.log | cut -c1-120)"; fi
  else v="reject: $(grep -a -m1 'error' $O/$n.log | cut -c1-170)"; fi
  echo "$n: $v"; done
