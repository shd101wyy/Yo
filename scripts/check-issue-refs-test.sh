#!/usr/bin/env bash
# Self-test for the duplicate rule of scripts/check-issue-refs.sh: every case
# builds a throwaway tree holding a copy of the script and a few issue docs, so
# it never reads the real issues/. Seconds.
#
#   bash scripts/check-issue-refs-test.sh
set -u
SCRIPT="$(cd "$(dirname "$0")" && pwd)/check-issue-refs.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
FAILED=0

# doc <tree> <dir under issues/ or "."> <name>: a well-formed doc of its kind.
doc() {
  local dir="$1/issues/$2"; [ "$2" = "." ] && dir="$1/issues"
  mkdir -p "$dir"
  case "$2" in
    questions) printf '# q\n\n## Recommendation\n\nx\n' > "$dir/$3" ;;
    .) printf '# bug\n\n**Severity:** S3\n' > "$dir/$3" ;;
    *) printf '# done\n\n**Status:** FIXED\n' > "$dir/$3" ;;
  esac
}

# case <name> <expected rc> <expected DUPLICATE line count> <dir:doc>...
run_case() {
  local name="$1" rc_want="$2" dup_want="$3"; shift 3
  local tree="$WORK/$name"
  mkdir -p "$tree/scripts" "$tree/issues"
  cp "$SCRIPT" "$tree/scripts/check-issue-refs.sh"
  printf "# issues\n" > "$tree/issues/README.md"
  local spec
  for spec in "$@"; do doc "$tree" "${spec%%:*}" "${spec#*:}"; done
  local out rc dups
  out=$(bash "$tree/scripts/check-issue-refs.sh" 2>&1); rc=$?
  dups=$(printf '%s\n' "$out" | grep -c '^DUPLICATE: ' || true)
  if [ "$rc" = "$rc_want" ] && [ "$dups" = "$dup_want" ]; then
    echo "ok   $name (rc=$rc, $dups DUPLICATE)"
  else
    echo "FAIL $name: rc=$rc (want $rc_want), $dups DUPLICATE (want $dup_want)"
    printf '%s\n' "$out" | sed 's/^/    /'
    FAILED=1
  fi
}

run_case unrelated-docs 0 0 .:a.md fixed:b.md retired:c.md questions:d.md
run_case root-and-fixed 1 1 .:a.md fixed:a.md
run_case root-and-retired 1 1 .:a.md retired:a.md
run_case root-and-questions 1 1 .:a.md questions:a.md
run_case fixed-and-retired 1 1 fixed:a.md retired:a.md
run_case fixed-and-questions 1 1 fixed:a.md questions:a.md
run_case retired-and-questions 1 1 retired:a.md questions:a.md
run_case three-places 1 1 .:a.md fixed:a.md questions:a.md
run_case two-separate-pairs 1 2 fixed:a.md questions:a.md fixed:b.md retired:b.md

[ "$FAILED" = 0 ] && echo "check-issue-refs self-test: all cases passed"
exit $FAILED
