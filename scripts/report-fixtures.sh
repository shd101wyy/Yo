#!/usr/bin/env bash
# What `yo check --report` says of the verifier's fixtures, against the record
# tests/spec/report-fixtures.golden (PROOF_KERNEL section 11.2, KR).
#
#   scripts/report-fixtures.sh <yo> [--record]
#
# A check that is proved no longer, or proved now, is a difference: read it, then record it.
# Four fixtures do not check on their own (E0634: a clause compares two `T` without a bound); the
# verifier's sweep reads them all the same. They are left out here.
# The page plans/reference/VERIFICATION_COVERAGE.md is checked against the record.
set -euo pipefail
yo=${1:?usage: report-fixtures.sh <yo> [--record]}
cd "$(dirname "$0")/.."
record=tests/spec/report-fixtures.golden
found=$(mktemp)
trap 'rm -f "$found" "$found.all"' EXIT
without=()
for f in abstract-identity generic-body-abstract generic-requires-ok spec-alias-generic; do without+=(--exclude "tests/spec/fixtures/valid/$f.yo"); done
"$yo" check tests/spec/fixtures/valid tests/prove-yir "${without[@]}" --std-path ./std --report > "$found.all"
grep '^tests/' "$found.all" > "$found"
if [ "${2:-}" = --record ]; then
  cp "$found" "$record"
  echo "recorded $(wc -l < "$record") checks, $(grep -c ': proved$' "$record") proved"
else
  diff -u "$record" "$found" || { echo "the report differs from $record: read the difference, then scripts/report-fixtures.sh <yo> --record" >&2; exit 1; }
  echo "$(wc -l < "$record") checks, $(grep -c ': proved$' "$record") proved, as recorded"
fi
