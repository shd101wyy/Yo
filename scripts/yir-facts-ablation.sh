#!/usr/bin/env bash
# Which rules of the loan-facts pass the corpus needs (plans/backlog/LOAN_FACTS_PASS.md
# §8.3): each program with a header `// expect: E0xxx` under tests/origins/ is checked
# with every rule switched off in turn (YO_BORROW_FACTS_ABLATE), and a rule counts for a
# program whose errors change without it. A rule that no program needs has no test.
#
#   YO=<yo binary> bash scripts/yir-facts-ablation.sh
#   JOBS=<n>    processes at once (default 4)
#   RULES=...   the rules that a program must need
set -uo pipefail
YO=${YO:-yo}
JOBS=${JOBS:-4}
RULES=${RULES:-"H1 H2 H3 H4 old-save C2 N1 N2 N3 N4 rule-3 rule-4 G6"}
[ -d tests/origins/unsound ] && [ -d std ] || { echo "run from the repository root" >&2; exit 2; }
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
grep -lE '^// expect: E0(910|911|912|923|942)$' tests/origins/unsound/*.yo tests/origins/facts/review/*.yo |
  while IFS= read -r prog; do printf '%s\t%s\n' "$prog" "$OUT/$(basename "$prog" .yo).log"; done > "$OUT/runs.tsv"
YO=$YO JOBS=$JOBS YO_BORROW_FACTS=1 YO_BORROW_FACTS_ABLATE=1 bash scripts/check-programs.sh "$OUT/runs.tsv"
find "$OUT" -name '*.log' | while IFS= read -r log; do
  grep -hoE '^\[loan-facts\] .* needs=[^ ]*' "$log" | sed 's/.* needs=//' | tr ',' '\n' | sort -u
done | sort | uniq -c | sort -rn | tee "$OUT/needed"
rc=0
for rule in $RULES; do
  awk -v r="$rule" '$2 == r { found = 1 } END { exit !found }' "$OUT/needed" || { echo "  FAIL no program needs $rule"; rc=1; }
done
exit $rc
