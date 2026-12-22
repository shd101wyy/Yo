#!/bin/sh
# A stand-in solver that logs every start beside itself, its `--version` probe
# included, and answers as Z3 would for a proof (`unsat`).
echo "start $*" >> "$(dirname "$0")/solver-calls.log"
if [ "$1" = "--version" ]; then
  echo "Z3 version 0.0.0 - cli-case stand-in"
  exit 0
fi
echo "unsat"
