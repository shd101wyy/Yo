#!/usr/bin/env bash
# tmp, not to be merged: SHARD=k/n; what only the tree checker refuses, or no checker judges, in the language tests.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
k=${SHARD%/*} n=${SHARD#*/}
export YO YO_MAIN_STACK_MB=4096 YO_BORROW_FACTS=alone YO_YIR=loans
one() {
  a=$("$YO" check "$1" --std-path ./std 2>&1); r=$?
  echo "$1 rc=$r"
  echo "$a" | grep -E '^\[alone\]|no verdict on|^error' | sort | uniq -c | cut -c1-260 | sed 's/^/    /'
}
export -f one
git ls-files 'tests/*.test.yo' | grep -v '^tests/internal\|^tests/cli-cases\|^tests/spec' | awk -v k="$k" -v n="$n" 'NR%n==k' | xargs -P "${JOBS:-2}" -I{} bash -c 'one {}'
exit 0
