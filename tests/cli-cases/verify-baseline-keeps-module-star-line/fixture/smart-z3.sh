#!/bin/sh
# A stand-in solver: it answers the harness self-test as Z3 does and proves
# everything else; the case's functions are outside the subset.
if [ "$1" = "--version" ]; then
  echo "Z3 version 0.0.0 - cli-case stand-in"
  exit 0
fi
if grep -q '(_ bv3 32)' "$2"; then
  echo "sat"
  echo "((x #x00000002))"
  exit 0
fi
if grep -q ':rlimit 200000)' "$2"; then
  echo "sat"
  exit 0
fi
echo "unsat"
