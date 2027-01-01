#!/bin/bash
# eval_work_ratchet.sh — the evaluator WORK ratchet (plans/archive/VALUES_BY_DEFAULT.md §6,
# "Evaluator performance", step 3). Counts the heap allocation calls made by
# `check src/main.yo` and compares the count with the recorded baseline in
# memory-ratchet.tsv. The sibling memory_ratchet.sh gates max RSS; this gates
# CPU work, which RSS does not see (v0.2.50 -> v0.2.61: check ./src 113 s ->
# 177 s with RSS +3%; RC traffic and malloc/free were most of the growth).
#
#   bash scripts/bootstrap/eval_work_ratchet.sh <libc-linked yo binary> <alloc_count.so>
#
# Wall time is no gate on ubuntu-latest (identical trees: 3:47 to 8:53). An
# allocation count is deterministic: the run is single-process, ASLR is off
# (setarch -R), so nothing address- or schedule-dependent can move it.
#
# The binary must call the C library's malloc DYNAMICALLY so the LD_PRELOAD
# counter (alloc_count.c) sees the calls. CI's stage-2 binary links the
# vendored mimalloc statically, so the job recompiles the stage-2 C with
# `-I scripts/bootstrap/libc_mimalloc`, whose stand-in <mimalloc.h> maps the
# mi_* calls onto malloc/free (the emitted C has no silent fallback: without a
# <mimalloc.h> it fails at its #include). The script refuses a binary that does not
# import malloc, and a count below a floor (a wrong binary measures ~nothing).
#
# Fails BOTH ways like memory_ratchet.sh: more than TOL_PCT above the baseline
# is a regression; more than TOL_PCT below means the baseline must be lowered
# in the same PR. A baseline of 0 means "not recorded yet": the run prints the
# measurement and fails. REPEAT=N runs the measurement N times, prints the
# spread and fails unless every run agrees (CI runs 2): the gate is only sound
# while the count is exact.
#
# The INSTRUCTION leg (plans/backlog/EVALUATOR_PERFORMANCE.md EP7, decision D5):
# the same runs also count the user-space instructions of the whole process
# tree through insn_count.c (perf_event_open, instructions:u), gated by
# check_src_main_instructions_u in memory-ratchet.tsv, ±INSN_TOL_PCT (2%) both ways, on the median of
# the runs. Allocation calls rank work differently from time: a linear scan that
# allocates nothing (the CTFE memo lookup was 25.8% of the CPU and 3.5% of the
# allocation calls) moves only this number. It is a gate only where a PMU is
# visible: on a box without one (GitHub's runners) or with
# kernel.perf_event_paranoid > 2, the leg prints SKIP and the allocation count
# alone decides. It never fails for want of a counter. INSN=0 turns it off.
# The count includes alloc_count.so's few instructions per allocation call
# (fixed per call, so exact as the call count is) and depends on the box's
# glibc (its CPU-dispatched memcpy/strlen) and on the checkout's path length
# (module keys are absolute paths), so the baseline belongs to one box; the
# TSV comment names it, and CI reports callgrind counts instead
# (eval_insn_report.sh).
#
# WORK=emit measures `compile src/main.yo --skip-c-compiler` instead of the
# check: the evaluation AND the code generator, which is what the build of the
# compiler waits for. Rows compile_src_main_alloc_calls and
# compile_src_main_instructions_u. The check alone did not see one sort of the
# type declarations that was 56% of an emission's instructions
# (plans/backlog/COMPILE_TIME.md §7.1, B1).
set -u
BIN="${1:?usage: eval_work_ratchet.sh <libc-linked yo binary> <alloc_count.so>}"
SHIM="${2:?usage: eval_work_ratchet.sh <libc-linked yo binary> <alloc_count.so>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
TSV="$HERE/memory-ratchet.tsv"
WORK="${WORK:-check}"
case "$WORK" in
  check) ROW=check_src_main; WHAT="check src/main.yo" ;;
  emit) ROW=compile_src_main; WHAT="compile src/main.yo --skip-c-compiler" ;;
  *) echo "FAIL: WORK must be check or emit, got '$WORK'"; exit 1 ;;
esac
KEY="${ROW}_alloc_calls"
TOL_PCT="${TOL_PCT:-5}"
REPEAT="${REPEAT:-1}"
FLOOR=1000000
INSN_KEY="${ROW}_instructions_u"
INSN_TOL_PCT="${INSN_TOL_PCT:-2}"
INSN="${INSN:-1}"
INSN_FLOOR=100000000000
base=$(awk -v k="$KEY" '$1 == k { print $2 }' "$TSV")
if [ -z "$base" ]; then
  echo "FAIL: no '$KEY' row in $TSV"
  exit 1
fi
if ! nm -D --undefined-only "$BIN" | awk '{ print $NF }' | grep -Eq '^malloc(@|$)'; then
  echo "FAIL: $BIN does not import malloc dynamically; the LD_PRELOAD counter would see nothing."
  echo "      Build it with -I scripts/bootstrap/libc_mimalloc (see the memory-ratchet job)."
  exit 1
fi
SHIM="$(cd "$(dirname "$SHIM")" && pwd)/$(basename "$SHIM")"
work=$(mktemp -d)
# The instruction leg: build the counter, probe the PMU, skip (never fail) without one.
insn_on=0
if [ "$INSN" = "0" ]; then
  echo "SKIP: instruction leg (INSN=0)"
elif ! cc -O2 -o "$work/insn_count" "$HERE/insn_count.c" > "$work/insn_cc.log" 2>&1; then
  echo "SKIP: instruction leg: insn_count.c did not compile ($(head -n 1 "$work/insn_cc.log"))"
elif "$work/insn_count" - true 2> "$work/insn_probe.log"; then
  insn_base=$(awk -v k="$INSN_KEY" '$1 == k { print $2 }' "$TSV")
  if [ -z "$insn_base" ]; then
    echo "FAIL: no '$INSN_KEY' row in $TSV"
    exit 1
  fi
  insn_on=1
else
  echo "SKIP: instruction leg: $(grep 'insn_count:' "$work/insn_probe.log" | head -n 1)"
  echo "      (no PMU visible here, or kernel.perf_event_paranoid > 2); allocation calls alone decide."
fi
cmd=(check src/main.yo --std-path ./std)
[ "$WORK" = emit ] && cmd=(compile src/main.yo --std-path ./std --optimize 2 --skip-c-compiler --backend c --emit-c-to "$work/emit.c")
first=""
counts=()
insns=()
for i in $(seq 1 "$REPEAT"); do
  out="$work/counts.$i"
  start=$(date +%s)
  # insn_count runs outside `env LD_PRELOAD=`, so the shim never counts the counter's own mallocs.
  pre=()
  [ "$insn_on" = 1 ] && pre=("$work/insn_count" "$work/insn.$i")
  setarch "$(uname -m)" -R "${pre[@]}" \
    env LD_PRELOAD="$SHIM" YO_ALLOC_COUNT_OUT="$out" \
    "$BIN" "${cmd[@]}" > "$work/log.$i" 2>&1
  rc=$?
  secs=$(( $(date +%s) - start ))
  if [ $rc -ne 0 ]; then
    echo "FAIL: $WHAT exited $rc"
    tail -40 "$work/log.$i"
    exit 1
  fi
  if [ ! -s "$out" ]; then
    echo "FAIL: the counter wrote no $out (did the process leave through _exit?)"
    exit 1
  fi
  echo "run $i (${secs} s wall, $(wc -l < "$out") process line(s)):"
  sed 's/^/  /' "$out"
  n=$(awk '{ for (f = 2; f <= 5; f++) { split($f, kv, "="); s += kv[2] } } END { printf "%.0f", s }' "$out")
  echo "  allocation calls (malloc+calloc+realloc+aligned): $n"
  counts+=("$n")
  if [ "$insn_on" = 1 ]; then
    ni=$(cut -d, -f1 "$work/insn.$i")
    grep 'multiplexed' "$work/log.$i" | sed 's/^/  /'
    echo "  instructions:u: $ni"
    insns+=("$ni")
  fi
  [ -z "$first" ] && first="$n"
done
if [ "$REPEAT" -gt 1 ]; then
  printf '%s\n' "${counts[@]}" | awk '
    NR == 1 { lo = $1; hi = $1 }
    { if ($1 < lo) lo = $1; if ($1 > hi) hi = $1 }
    END { printf "spread over %d runs: min %.0f, max %.0f, max-min %.0f (%.4f%%)\n", NR, lo, hi, hi - lo, (hi - lo) * 100.0 / lo }'
  if [ "$(printf '%s\n' "${counts[@]}" | sort -u | wc -l)" -ne 1 ]; then
    echo "FAIL: the runs disagree. The ratchet assumes an exact count (2026-10-14: three runs agreed"
    echo "      to the call); something in check now depends on addresses, time or scheduling."
    echo "      Find it (hash iteration over pointers is the usual suspect) before trusting this gate."
    exit 1
  fi
fi
n="$first"
fail=0
echo "$WHAT: ${n} allocation calls; baseline ${base}, tolerance ±${TOL_PCT}%"
if [ "$n" -lt "$FLOOR" ]; then
  echo "FAIL: ${n} allocation calls is below the ${FLOOR} floor — the counter is not seeing the evaluator's allocations."
  exit 1
fi
hi=$(( base * (100 + TOL_PCT) / 100 ))
lo=$(( base * (100 - TOL_PCT) / 100 ))
if [ "$base" -eq 0 ]; then
  echo "FAIL: baseline not recorded yet — set '$KEY' in scripts/bootstrap/memory-ratchet.tsv to ${n}"
  fail=1
elif [ "$n" -gt "$hi" ]; then
  echo "FAIL: evaluator work regression — ${n} allocation calls > ${hi} (baseline ${base} + ${TOL_PCT}%)."
  echo "      Find the new copies before merging (a clone in a hot loop, a by-value String/ArrayList"
  echo "      parameter that should be a & lend); raise the baseline only for a deliberate, explained cost."
  fail=1
elif [ "$n" -lt "$lo" ]; then
  echo "FAIL: evaluator work improved beyond the ratchet — ${n} < ${lo}. Lower '$KEY' in"
  echo "      scripts/bootstrap/memory-ratchet.tsv to ${n} in this PR so the win is kept."
  fail=1
else
  echo "PASS: allocation calls within ±${TOL_PCT}% of the baseline"
fi
if [ "$insn_on" = 1 ]; then
  # The median of the runs (the mean of the middle two for an even REPEAT).
  ni=$(printf '%s\n' "${insns[@]}" | sort -n | awk '{ v[NR] = $1 } END { if (NR % 2) printf "%.0f", v[(NR + 1) / 2]; else printf "%.0f", (v[NR / 2] + v[NR / 2 + 1]) / 2 }')
  if [ "$REPEAT" -gt 1 ]; then
    printf '%s\n' "${insns[@]}" | awk '
      NR == 1 { lo = $1; hi = $1 }
      { if ($1 < lo) lo = $1; if ($1 > hi) hi = $1 }
      END { printf "instructions:u spread over %d runs: min %.0f, max %.0f, max-min %.0f (%.7f%%)\n", NR, lo, hi, hi - lo, (hi - lo) * 100.0 / lo }'
  fi
  echo "$WHAT: ${ni} instructions:u (median); baseline ${insn_base}, tolerance ±${INSN_TOL_PCT}%"
  ihi=$(awk -v b="$insn_base" -v t="$INSN_TOL_PCT" 'BEGIN { printf "%.0f", b * (100 + t) / 100 }')
  ilo=$(awk -v b="$insn_base" -v t="$INSN_TOL_PCT" 'BEGIN { printf "%.0f", b * (100 - t) / 100 }')
  if [ "$ni" -lt "$INSN_FLOOR" ]; then
    echo "FAIL: ${ni} instructions is below the ${INSN_FLOOR} floor — the counter did not see the run."
    fail=1
  elif [ "$insn_base" -eq 0 ]; then
    echo "FAIL: instruction baseline not recorded yet — set '$INSN_KEY' in scripts/bootstrap/memory-ratchet.tsv to ${ni}"
    fail=1
  elif [ "$ni" -gt "$ihi" ]; then
    echo "FAIL: evaluator work regression — ${ni} instructions > ${ihi} (baseline ${insn_base} + ${INSN_TOL_PCT}%)."
    echo "      Allocation calls do not see a scan that allocates nothing: profile it"
    echo "      (cpu_sample.c + prof.py, .github/instructions/debugging.instructions.md) before merging."
    fail=1
  elif [ "$ni" -lt "$ilo" ]; then
    echo "FAIL: evaluator work improved beyond the ratchet — ${ni} < ${ilo} instructions. Lower '$INSN_KEY' in"
    echo "      scripts/bootstrap/memory-ratchet.tsv to ${ni} in this PR so the win is kept."
    fail=1
  else
    echo "PASS: instructions within ±${INSN_TOL_PCT}% of the baseline"
  fi
fi
exit $fail
