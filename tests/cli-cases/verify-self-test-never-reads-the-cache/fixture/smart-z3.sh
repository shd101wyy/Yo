#!/bin/sh
# A stand-in solver with two moods, read from the file `mode` beside it.
# `good` answers the harness self-test as Z3 does (`1+1==2` is unsat, `1+1==3`
# is sat with a model) and proves everything else; `lying` answers `unsat` to
# every query. Both report one fixed version, so they share a cache identity.
here=$(dirname "$0")
if [ "$1" = "--version" ]; then
  echo "Z3 version 0.0.0 - cli-case stand-in"
  exit 0
fi
if [ "$(cat "$here/mode")" = "good" ] && grep -q '(_ bv3 32)' "$2"; then
  echo "sat"
  echo '(error "line 11 column 15: unsat core is not available")'
  echo "((x #x00000002))"
  exit 0
fi
# In `good` mode S2b's probes (`ensures-trivial`, `requires-sat`, small budget)
# answer `sat`: the clause is not trivial and the requires is met.
if [ "$(cat "$here/mode")" = "good" ] && grep -q ':rlimit 200000)' "$2"; then
  echo "sat"
  exit 0
fi
echo "unsat"
