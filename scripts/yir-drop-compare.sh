#!/usr/bin/env bash
# O1 of the lowered IR (plans/backlog/LOWERED_IR.md §14.4, CK1's third item;
# plans/backlog/LOAN_FACTS_PASS.md §8.2): the C emitter's drop trace equals
# the lowered body's `drop` and `storage_dead` statements, or the difference
# has a row of tests/origins/facts/DROPS.tsv.
#
# Each program is one `yo compile --skip-c-compiler` under YO_DROP_TRACE and
# YO_YIR, one process a program: a node id is the same number for the
# emitter's lines and the body's only inside one process. The logs go to
# scripts/yir-drop-compare.py, which says what is compared.
#
# Usage (from the repository root):
#   YO=<yo binary> bash scripts/yir-drop-compare.sh [options] [<program>…]
#     --only <set>        origins | tests (repeatable; default both, when no
#                         program is named)
#     --gate ck1          fail on an open `facts-wrong` row too
#     --slots both        report a frame slot of a local that is not live too
#     --allow-unlowered   count the emitted bodies that were not lowered, do
#                         not fail
#   JOBS=<n>              programs compiled at once (default 4)
#   SHARD=<i>/<n>         CI: the programs whose index is i modulo n
#   OUT=<dir>             keep the logs and the manifest there
#   KNOBS="A=1 B=2"       the environment of each compile (default
#                         "YO_DROP_TRACE=1 YO_YIR=all YO_BORROW_FACTS=pass")
# The sets: `origins` is every program of tests/origins/unsound whose header
# says `// expect: accept` (a rejected one emits nothing); `tests` is every
# language test file (not tests/internal, tests/cli-cases, tests/origins or
# tests/spec), compiled as `yo test` compiles it, with `--test-harness` naming
# all its top-level tests. A program named on the command line is a unit
# under its path; a `*.test.yo` is compiled the same way.

set -uo pipefail

YO=${YO:-yo}
ROOT=$PWD
JOBS=${JOBS:-4}
KNOBS=${KNOBS:-"YO_DROP_TRACE=1 YO_YIR=all YO_BORROW_FACTS=pass"}
[ -d tests/origins/unsound ] && [ -d std ] || { echo "run from the repository root" >&2; exit 2; }

sets=()
progs=()
args=()
while [ $# -gt 0 ]; do
  case "$1" in
    --only) sets+=("${2:-}"); shift 2 ;;
    --gate) args+=(--gate "${2:-}"); shift 2 ;;
    --slots) args+=(--slots "${2:-}"); shift 2 ;;
    --allow-unlowered) args+=(--allow-unlowered); shift ;;
    --*) echo "unknown option $1" >&2; exit 2 ;;
    *) progs+=("$1"); shift ;;
  esac
done
[ ${#sets[@]} -gt 0 ] || [ ${#progs[@]} -gt 0 ] || sets=(origins tests)

shard_i=0
shard_n=1
if [ -n "${SHARD:-}" ]; then
  if ! [[ "$SHARD" =~ ^([0-9]+)/([0-9]+)$ ]] || [ "${BASH_REMATCH[2]}" -lt 1 ] ||
    [ "${BASH_REMATCH[1]}" -ge "${BASH_REMATCH[2]}" ]; then
    echo "SHARD must be <index>/<count> with index < count, got '$SHARD'" >&2
    exit 2
  fi
  shard_i=${BASH_REMATCH[1]}
  shard_n=${BASH_REMATCH[2]}
fi

if [ -n "${OUT:-}" ]; then
  mkdir -p "$OUT"
else
  OUT=$(mktemp -d)
  trap 'rm -rf "$OUT"' EXIT
fi
mkdir -p "$OUT/logs" "$OUT/c"
units="$OUT/units.tsv" # <id> TAB <program>
: >"$units"

for set in "${sets[@]}"; do
  case "$set" in
    origins)
      while IFS= read -r prog; do
        [ "$(sed -n 's|^// expect: *||p' "$prog" | head -1)" = accept ] || continue
        printf 'unsound/%s\t%s\n' "$(basename "$prog" .yo)" "$prog" >>"$units"
      done < <(find tests/origins/unsound -maxdepth 1 -name '*.yo' | LC_ALL=C sort)
      ;;
    tests)
      while IFS= read -r prog; do
        printf '%s\t%s\n' "${prog%.test.yo}" "$prog" >>"$units"
      done < <(find tests -name '*.test.yo' -not -path 'tests/internal/*' -not -path 'tests/cli-cases/*' \
        -not -path 'tests/origins/*' -not -path 'tests/spec/*' | LC_ALL=C sort)
      ;;
    *) echo "--only is origins or tests, got '$set'" >&2; exit 2 ;;
  esac
done
for prog in "${progs[@]}"; do
  [ -f "$prog" ] || { echo "no program $prog" >&2; exit 2; }
  printf '%s\t%s\n' "${prog%.yo}" "$prog" >>"$units"
done

manifest="$OUT/manifest.tsv" # <id> TAB <log>
runs="$OUT/runs.tsv"         # <program> TAB <log>
: >"$manifest"
: >"$runs"
idx=0
while IFS=$'\t' read -r id prog; do
  if [ $((idx % shard_n)) -eq "$shard_i" ]; then
    log="$OUT/logs/${id//\//__}.log"
    printf '%s\t%s\n' "$id" "$log" >>"$manifest"
    printf '%s\t%s\n' "$prog" "$log" >>"$runs"
  fi
  idx=$((idx + 1))
done <"$units"

export YO ROOT KNOBS OUT
compile_one() { # <program> <log>
  local prog=$1 log=$2 extra=() c n
  c="$OUT/c/$(basename "$log" .log).c"
  case "$prog" in
    *.test.yo)
      # The ordinals of the file's top-level `test(...)` declarations.
      n=$(grep -c '^test(' "$prog")
      if [ "$n" -eq 0 ]; then
        echo "no top-level test in $prog" >"$log"
        echo "rc=0" >>"$log"
        return
      fi
      extra=(--test-harness "$(seq -s, 0 $((n - 1)))")
      ;;
  esac
  # shellcheck disable=SC2086
  env $KNOBS timeout "${COMPILE_TIMEOUT:-900}" "$YO" compile "$prog" "${extra[@]}" --std-path "$ROOT/std" \
    --skip-c-compiler --backend c --emit-c-to "$c" >"$log" 2>&1
  echo "rc=$?" >>"$log"
  rm -f "$c"
}
export -f compile_one
tr '\t\n' '\0\0' <"$runs" | xargs -0 -n 2 -P "$JOBS" bash -c 'compile_one "$0" "$1"'

# A compile that failed says nothing of drops: it is its own failure.
rc=0
while IFS=$'\t' read -r id log; do
  status=$(tail -1 "$log")
  if [ "$status" != "rc=0" ]; then
    echo "  FAIL $id: the compile ended with ${status#rc=}; its last lines:"
    grep -v '^\[drop-trace\] \|^\[yir-drops\] \|^\[yir\] ' "$log" | tail -4 | sed 's/^/    /'
    rc=1
  fi
done <"$manifest"

[ "$shard_n" -gt 1 ] && args+=(--partial)
python3 -I scripts/yir-drop-compare.py --manifest "$manifest" --ledger tests/origins/facts/DROPS.tsv "${args[@]}" || rc=1
exit $rc
