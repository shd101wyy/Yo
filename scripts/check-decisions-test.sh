#!/usr/bin/env bash
# Self-test for scripts/check-decisions.sh: every case builds a throwaway tree
# holding a copy of the script, a two-code diagnostics registry, a small
# DECISIONS.tsv and its baseline, so it never reads the real registry. Seconds.
#
#   bash scripts/check-decisions-test.sh
set -u
SCRIPT="$(cd "$(dirname "$0")" && pwd)/check-decisions.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
FAILED=0
T=$'\t'

# A registry that passes: a decided row with a code and a path, a decided row
# with `none`, a void row and a superseded one.
GOOD="id${T}status${T}tags${T}rule${T}anchor${T}check
P.D1${T}decided${T}derive,traits${T}A rule.${T}plans/P.md §1 D1${T}E0011, tests/a.test.yo
P.D2${T}decided${T}derive${T}Another rule.${T}plans/P.md${T}none: nothing enforces it yet
P.D3${T}void${T}derive${T}A voided rule.${T}plans/P.md${T}-
P.D4${T}superseded-by P.D1${T}derive${T}An old rule.${T}plans/P.md${T}-"

# make_tree <name> <registry text> <baseline count>: the tree for one case.
make_tree() {
  local tree="$WORK/$1"
  mkdir -p "$tree/scripts" "$tree/plans" "$tree/src" "$tree/tests" "$tree/issues/questions"
  cp "$SCRIPT" "$tree/scripts/check-decisions.sh"
  printf 'E_MACRO_SIGNATURE :: "E0011";\nE_UNUSED :: "E0999";\n' > "$tree/src/diagnostics.yo"
  printf '{ E_MACRO_SIGNATURE, E_UNUSED } :: import("./diagnostics.yo");\nentry(E_MACRO_SIGNATURE);\n' > "$tree/src/diagnostics-registry.yo"
  printf '# P\n' > "$tree/plans/P.md"
  printf 'test\n' > "$tree/tests/a.test.yo"
  printf '%s\n' "$2" > "$tree/plans/DECISIONS.tsv"
  printf '# count\n%s\n' "$3" > "$tree/plans/DECISIONS.none-baseline"
  printf '%s' "$tree"
}

# run_case <name> <expected rc> <expected output fragment> <tree>
run_case() {
  local out rc
  out=$(bash "$4/scripts/check-decisions.sh" 2>&1)
  rc=$?
  if [ "$rc" = "$2" ] && printf '%s' "$out" | grep -qF -- "$3"; then
    echo "ok   $1 (rc=$rc)"
  else
    echo "FAIL $1: rc=$rc (want $2), want output containing: $3"
    printf '%s\n' "$out" | sed 's/^/    /'
    FAILED=1
  fi
}

run_case good 0 "all good" "$(make_tree good "$GOOD" 1)"
run_case bad-column-count 1 "tabs, want 5" \
  "$(make_tree cols "$GOOD
P.D5${T}decided${T}derive${T}Five columns.${T}plans/P.md" 1)"
run_case missing-check-path 1 "check path tests/gone.test.yo does not exist" \
  "$(make_tree path "${GOOD/tests\/a.test.yo/tests/gone.test.yo}" 1)"
run_case none-grew 1 "NONE GREW" \
  "$(make_tree grew "$GOOD
P.D5${T}decided${T}derive${T}A new rule.${T}plans/P.md${T}none: later" 1)"
run_case none-shrank 1 "NONE SHRANK" "$(make_tree shrank "$GOOD" 2)"
run_case unknown-code 1 "E0012 is not a code" "$(make_tree code "${GOOD/E0011/E0012}" 1)"
run_case unexplained-code 1 "E0999 is not a code" "$(make_tree unexpl "${GOOD/E0011/E0999}" 1)"
run_case unknown-status 1 "is not decided, void or superseded-by" \
  "$(make_tree status "${GOOD/${T}void${T}/${T}proposed${T}}" 1)"
run_case duplicate-id 1 "id P.D1 repeats line 2" "$(make_tree dup "${GOOD/P.D2/P.D1}" 1)"
run_case superseded-by-nothing 1 "superseded by P.D9, which is not a row" \
  "$(make_tree sup "${GOOD/superseded-by P.D1/superseded-by P.D9}" 1)"
run_case missing-anchor 1 "anchor file plans/Q.md does not exist" \
  "$(make_tree anchor "${GOOD/plans\/P.md §1 D1/plans/Q.md §1 D1}" 1)"
run_case void-with-check 1 "so its check is \"-\"" \
  "$(make_tree voidchk "${GOOD/plans\/P.md${T}-/plans/P.md${T}tests/a.test.yo}" 1)"
run_case bad-tag 1 "is not lowercase-hyphenated" "$(make_tree tag "${GOOD/derive,traits/Derive, traits}" 1)"

tree=$(make_tree touches-ok "$GOOD" 1)
# shellcheck disable=SC2016 # the backticks are Markdown, not a command
printf '# A proposal\n\n**Touches:** `P.D1`, P.D2\n\n```text\nTouches: P.D3\n```\n' > "$tree/plans/prop.md"
run_case touches-ok 0 "1 Touches: lines" "$tree"
tree=$(make_tree touches-void "$GOOD" 1)
qdir="$tree/issues/questions"
printf '# q\n\nTouches: P.D3\n' > "$qdir/q.md"
run_case touches-void 1 "Touches: P.D3 is void" "$tree"
tree=$(make_tree touches-missing "$GOOD" 1)
printf '# A proposal\n\nTouches: P.D1, P.D7\n' > "$tree/plans/prop.md"
run_case touches-missing 1 "Touches: P.D7 is not a row" "$tree"
tree=$(make_tree touches-archive "$GOOD" 1)
mkdir -p "$tree/plans/archive"
printf '# old\n\nTouches: P.D7\n' > "$tree/plans/archive/old.md"
run_case touches-archive-ignored 0 "0 Touches: lines" "$tree"

[ "$FAILED" = 0 ] && echo "check-decisions self-test: all cases passed"
exit $FAILED
