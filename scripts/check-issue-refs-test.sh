#!/usr/bin/env bash
# Self-test for scripts/check-issue-refs.sh: every case builds a throwaway tree
# holding a copy of the script and a few issue docs, so it never reads the real
# issues/. Seconds.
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

# finding <name> <expected output> <shell commands that build the tree>: the
# whole output, in a tree with a clean doc of each kind beside the seeded one.
finding() {
  local name="$1" want="$2" tree="$WORK/$1" out
  mkdir -p "$tree/scripts"
  cp "$SCRIPT" "$tree/scripts/check-issue-refs.sh"
  doc "$tree" . clean.md; doc "$tree" fixed done.md; doc "$tree" questions ask.md
  printf "# issues\n" > "$tree/issues/README.md"
  (cd "$tree" && eval "$3")
  out=$(bash "$tree/scripts/check-issue-refs.sh" 2>&1)
  if [ "$out" = "$want" ]; then
    echo "ok   $name"
  else
    echo "FAIL $name: got"
    printf '%s\n' "$out" | sed 's/^/    /'
    FAILED=1
  fi
}

# `$d` stands for the directory's name, so that this file cites no doc that the
# real tree lacks.
d=issues
clean="$d/: no duplicated docs, all cited paths resolve, every open doc triaged"

finding closed-reads-open \
  "$d/fixed/o.md: filed as closed but its status line still reads OPEN
    **Status:** OPEN" \
  'printf "# t\n\n**Status:** OPEN\n" > "$d/fixed/o.md"'
finding closed-was-open "$clean" \
  'printf "# t\n\n**Status:** was OPEN\n" > "$d/fixed/o.md"'
finding open-doc-without-severity \
  "$d/n.md: open bug doc with no **Severity:** S1|S2|S3 line (scale: $d/README.md)" \
  ': > "$d/n.md"'
finding question-without-recommendation \
  "$d/questions/n.md: design question with no ## Recommendation section (state a position for the maintainer)" \
  ': > "$d/questions/n.md"'
finding question-with-severity \
  "$d/questions/s.md: questions/ doc carries a Severity line — design decisions are not bugs; drop it" \
  'printf "**Severity:** S2\n## Recommendation\n" > "$d/questions/s.md"'
finding unresolved-citation \
  "./c.txt:1: does not resolve -> $d/fixed/gone.md
    see $d/fixed/gone.md and $d/clean.md" \
  'printf "  see %s and %s\n" "$d/fixed/gone.md" "$d/clean.md" > c.txt'
finding quoted-command-and-triage-index "$clean" \
  'printf "git mv %s x\n%s\n" "$d/fixed/gone.md" "$d/TRIAGE.md" > c.txt'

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
