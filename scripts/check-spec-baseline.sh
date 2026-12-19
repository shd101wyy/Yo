#!/usr/bin/env bash
# The spec baselines may only shrink (plans/backlog/DEFAULT_ON_VERIFICATION.md
# §2.4 item 9, D11a): a line of `std/spec-baseline.tsv` or `spec-baseline.tsv`
# (the compiler's, beside yo.toml) that the base revision's file does not hold
# is a new unspecified function let through, and fails. A deleted line, or a
# changed reason on a kept line, passes. A line is keyed by its first two
# columns, `<module>\t<name>`; `#` lines and blank lines are not lines.
#
# The base is origin/develop (SPEC_BASELINE_BASE overrides it). A file the base
# does not have is new and passes; a file the base has and the tree deleted
# fails (deleting it would switch the rule off); a shallow checkout fetches the
# base first.
#
# Exit 1 on any finding, 0 otherwise.
#
#   bash scripts/check-spec-baseline.sh
#   SPEC_BASELINE_BASE=HEAD~1 bash scripts/check-spec-baseline.sh
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

BASE="${SPEC_BASELINE_BASE:-origin/develop}"
FILES=(std/spec-baseline.tsv spec-baseline.tsv)

if ! git rev-parse --verify --quiet "$BASE^{commit}" > /dev/null; then
  if [ "$BASE" = "origin/develop" ]; then
    GIT_TERMINAL_PROMPT=0 git fetch --quiet --depth=1 origin develop:refs/remotes/origin/develop || true
  fi
  if ! git rev-parse --verify --quiet "$BASE^{commit}" > /dev/null; then
    echo "check-spec-baseline: base '$BASE' is not a commit" >&2
    exit 1
  fi
fi

keys() {
  awk -F'\t' '!/^#/ && NF >= 2 && $1 != "" { print $1 "\t" $2 }' | sort -u
}

status=0
for f in "${FILES[@]}"; do
  if [ ! -f "$f" ]; then
    # Deleting a baseline file that the base holds would switch D11a's rule
    # off for its package: a file the base has must still exist here.
    if git cat-file -e "$BASE:$f" 2> /dev/null; then
      echo "check-spec-baseline: $f is deleted (the $BASE copy holds it): the file may only shrink, never be removed" >&2
      status=1
    fi
    continue
  fi
  if ! git cat-file -e "$BASE:$f" 2> /dev/null; then
    echo "check-spec-baseline: $f is new at $BASE: $(keys < "$f" | wc -l) line(s)"
    continue
  fi
  added=$(comm -13 <(git show "$BASE:$f" | keys) <(keys < "$f"))
  if [ -n "$added" ]; then
    echo "check-spec-baseline: $f gained line(s) its $BASE copy does not hold: the file may only shrink, so specify each function instead (a contract or a law naming it):" >&2
    echo "$added" | sed 's/^/  /' | tr '\t' ' ' >&2
    status=1
  else
    echo "check-spec-baseline: $f holds no line its $BASE copy does not ($(keys < "$f" | wc -l) line(s))"
  fi
done
exit $status
