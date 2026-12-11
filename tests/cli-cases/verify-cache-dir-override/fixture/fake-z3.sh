#!/bin/sh
# A stand-in solver for the verify-cache cases: it answers `unsat` (every
# obligation proves) and logs one line per query beside itself.
if [ "$1" = "--version" ]; then
  echo "Z3 version 0.0.0 - cli-case stand-in"
  exit 0
fi
echo "query" >> "$(dirname "$0")/solver-calls.log"
# S2b's probes (`ensures-trivial`, `requires-sat`) run at the small budget:
# answering them `sat` says the clause is not trivial and the requires is met.
if grep -q ':rlimit 200000)' "$2"; then
  echo "sat"
  exit 0
fi
echo "unsat"
