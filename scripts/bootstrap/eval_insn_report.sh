#!/bin/bash
# eval_insn_report.sh — callgrind instruction counts (Ir) of `yo check` on two
# fixed small inputs, REPORTED and never gated: the CI half of the instruction
# column (plans/backlog/EVALUATOR_PERFORMANCE.md EP7, decision D5). GitHub's
# runners expose no PMU, so eval_work_ratchet.sh's perf_event_open leg skips
# there; valgrind counts instructions without one.
#
#   bash scripts/bootstrap/eval_insn_report.sh <yo binary>
#
# Inputs (run from the repository root, so module paths and std are the tree's):
#   scripts/bootstrap/eval-work/empty.yo  the floor: `check` of an empty main is the prelude
#   scripts/bootstrap/eval-work/small.yo  String, ArrayList, HashMap and fmt (the study's §2.3 program)
#
# Prints one line per input and appends a table to $GITHUB_STEP_SUMMARY when it
# is set. Exits 0 whatever happens (no valgrind, a failed check, a missing
# count), printing a `::warning::` line instead: the numbers are informative.
# Callgrind's Ir is deterministic for one binary, input and checkout path, so
# two runs of one tree agree; compare them across runs of the same workflow
# job, not with a local count (another glibc, another path). CI measures the
# shipped stage-2 binary (mimalloc) in the memory-ratchet job's `rss` leg.
#
# Locally: the same command (valgrind is in the nix shell). For a per-function
# table, keep the output (KEEP=<dir>) and read it with
#   callgrind_annotate KEEP/cg.empty.out | head -40
# or, on a YO_DEBUG_FN_ORIGIN=1 build, with scripts/bootstrap/cgmap.py.
set -u
BIN="${1:?usage: eval_insn_report.sh <yo binary>}"
INPUTS="scripts/bootstrap/eval-work/empty.yo scripts/bootstrap/eval-work/small.yo"
warn() { echo "::warning::eval_insn_report: $*"; }
if ! command -v valgrind > /dev/null 2>&1; then
  warn "valgrind is not installed; no instruction report."
  exit 0
fi
out="${KEEP:-$(mktemp -d)}"
mkdir -p "$out"
rows=()
for f in $INPUTS; do
  name=$(basename "$f" .yo)
  start=$(date +%s)
  valgrind --tool=callgrind --callgrind-out-file="$out/cg.$name.out" \
    "$BIN" check "$f" --std-path ./std > "$out/$name.log" 2>&1
  rc=$?
  secs=$(( $(date +%s) - start ))
  ir=$(sed -n 's/^==[0-9]*== Collected : \([0-9]*\)$/\1/p' "$out/$name.log" | tail -n 1)
  if [ $rc -ne 0 ] || [ -z "$ir" ]; then
    warn "check $f under callgrind: rc=$rc, Ir='${ir}' (${secs} s)"
    tail -20 "$out/$name.log"
    ir="(none)"
  fi
  echo "check $f: Ir $ir (callgrind, ${secs} s)"
  rows+=("| \`$f\` | $ir | ${secs} s |")
done
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  {
    echo "### Instruction counts of \`yo check\` (callgrind Ir; reported, not gated)"
    echo
    echo "| Input | Ir | Wall under callgrind |"
    echo "| --- | ---: | ---: |"
    printf '%s\n' "${rows[@]}"
  } >> "$GITHUB_STEP_SUMMARY"
fi
exit 0
