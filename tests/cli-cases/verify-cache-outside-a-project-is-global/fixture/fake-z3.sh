#!/bin/sh
# A stand-in solver for the verify-cache cases: it answers `unsat` (every
# obligation proves) and logs one line per query beside itself.
if [ "$1" = "--version" ]; then
  echo "Z3 version 0.0.0 - cli-case stand-in"
  exit 0
fi
echo "query" >> "$(dirname "$0")/solver-calls.log"
echo "unsat"
