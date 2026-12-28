#!/usr/bin/env bash
# `yo test` with several files in one binary (`--together`): a module the files share is evaluated once.
#
#   scripts/test-groups.sh <yo> <files in a group> <which tests>... -- <how to run them>...
#   scripts/test-groups.sh ./yo 16 ./tests --exclude tests/internal --shard 0/4 -- --c-compiler clang
#
# <which tests> are the paths and options `yo test --list` takes. A group that fails, or does not compile
# together, runs again file by file: a red test is reported under its file, as `yo test` would report it. A group
# whose files all pass alone is a warning, not a failure.
# EXIT: 0 only if every file passed, in its group or alone.
set -uo pipefail
yo=$1 size=$2; shift 2
which=()
while [ $# -gt 0 ] && [ "$1" != -- ]; do which+=("$1"); shift; done
[ $# -gt 0 ] && shift

list=$("$yo" test "${which[@]}" --together --list) || { echo "test-groups.sh: --list failed" >&2; exit 2; }
files=()
while IFS= read -r f; do files+=("$f"); done < <(cut -f1 <<< "$list" | uniq)
[ -n "${files[0]:-}" ] || { echo "test-groups.sh: no tests" >&2; exit 2; }

red=()
for ((i = 0; i < ${#files[@]}; i += size)); do
  group=("${files[@]:i:size}")
  start=$SECONDS
  echo "::group::${group[0]} and $((${#group[@]} - 1)) more"
  "$yo" test "${group[@]}" --together --compile-timeout-ms 3600000 "$@"
  rc=$?
  echo "::endgroup::"
  echo "${group[0]} and $((${#group[@]} - 1)) more: rc=$rc, $((SECONDS - start)) s"
  [ $rc = 0 ] && continue
  before=${#red[@]}
  for f in "${group[@]}"; do "$yo" test "$f" "$@" || red+=("$f"); done
  [ ${#red[@]} = "$before" ] && echo "::warning::the files from ${group[0]} on fail together and pass alone"
done
echo "${#files[@]} files, ${#red[@]} red"
[ ${#red[@]} = 0 ] && exit 0
printf '::error::red: %s\n' "${red[@]}"
exit 1
