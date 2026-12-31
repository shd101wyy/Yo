#!/bin/bash
# chunked_gate.sh — the BEHAVIORAL fixpoint gate for chunked C emission
# (plans/reference/CHUNKED_C_EMISSION.md step 5).
#
#   S1=<a working yo binary> N=<chunks> bash scripts/bootstrap/chunked_gate.sh
#
# SIDE splits the gate across machines (test.yml runs the two sides as parallel
# legs of the `chunked-gate` job, and `chunked-gate-compare` scores them):
#   SIDE=single  / SIDE=chunked   build that compiler and emit its C to
#                                 /tmp/${P}_emit_<side>.c, no comparison
#   SIDE=compare                  score two emissions already at those paths
# Unset (the default) runs both sides and the comparison on this machine.
#
# The bootstrap fixpoint scripts prove that the compiler's DEFAULT emission is
# stable (stage2 = stage3). They say nothing about `--emit-chunks`, because
# they never pass it. This gate closes that hole from the other side: it builds
# the compiler ONCE normally and ONCE chunked, then checks that the two
# resulting binaries emit BYTE-IDENTICAL C for the same input.
#
# That is the strongest statement available about the linkage split. A chunked
# build rewrites linkage across ~175k functions, duplicates the RC hot path and
# the constructors into every translation unit, and splits the
# address-identity statics — if any of that changed program BEHAVIOUR, the two
# compilers would disagree on some emitted byte. They do not.
#
# Cost: two full self-builds plus two self-emits (~12 min on an M4, and a lot
# of RAM). Since Phase 1 (plans/reference/INCREMENTAL_COMPILATION_ZIG_LESSONS.md §4)
# made `--emit-chunks auto` the default for DEBUG `yo build` executables,
# chunking IS a default path, so test.yml runs this as the `chunked-gate` job
# on every code PR (against the shared suite-candidate binary).
set -u
cd "$(dirname "$0")/../.." || exit 2
SIDE=${SIDE:-all}
P=${P:-chgate}
case "$SIDE" in
  all) sides="single chunked" ;;
  single | chunked) sides=$SIDE ;;
  compare) sides="" ;;
  *) echo "SIDE must be single, chunked or compare, got '$SIDE'" >&2; exit 2 ;;
esac
if [ -n "$sides" ]; then
  S1=${S1:?set S1 to a working yo binary}
  N=${N:-4}
fi

fail() { echo "GATE_FAILED: $*"; exit 1; }

# What an earlier run left at these paths must not stand in for this run's.
for side in $sides; do rm -f "/tmp/${P}_${side}" "/tmp/${P}_emit_${side}.c"; done

for side in $sides; do
  if [ "$side" = single ]; then
    echo "== building the compiler normally =="
    "$S1" compile src/main.yo --optimize 2 -o "/tmp/${P}_single" --std-path ./std > "/tmp/${P}_single_build.log" 2>&1
    rc=$?
    echo "SINGLE_BUILD_RC=$rc"
  else
    echo "== building the compiler with --emit-chunks $N =="
    "$S1" compile src/main.yo --optimize 2 --emit-chunks "$N" -o "/tmp/${P}_chunked" --std-path ./std > "/tmp/${P}_chunked_build.log" 2>&1
    rc=$?
    echo "CHUNKED_BUILD_RC=$rc"
    grep -E '^chunks: ' "/tmp/${P}_chunked_build.log" || true
  fi
  [ "$rc" -eq 0 ] || fail "the $side build exited $rc (/tmp/${P}_${side}_build.log)"
  [ -x "/tmp/${P}_${side}" ] || fail "/tmp/${P}_${side} was not built"
done

[ -z "$sides" ] || echo "== the built binaries emit the compiler's own C =="
for side in $sides; do
  "/tmp/${P}_${side}" compile src/main.yo --optimize 2 --skip-c-compiler \
    --backend c --emit-c-to "/tmp/${P}_emit_${side}.c" --std-path ./std > "/tmp/${P}_emit_${side}.log" 2>&1
  rc=$?
  echo "$(echo "$side" | tr '[:lower:]' '[:upper:]')_EMIT_RC=$rc"
  [ "$rc" -eq 0 ] || fail "the $side-built compiler's emission exited $rc (/tmp/${P}_emit_${side}.log)"
  [ -s "/tmp/${P}_emit_${side}.c" ] || fail "/tmp/${P}_emit_${side}.c was not emitted"
done

# One side alone has nothing to compare: its emission is scored by SIDE=compare.
if [ "$SIDE" = single ] || [ "$SIDE" = chunked ]; then exit 0; fi

# A "Failed to transpile" marker in either emission would make a byte-identical
# comparison vacuous — both could be equally hollow.
for f in "/tmp/${P}_emit_single.c" "/tmp/${P}_emit_chunked.c"; do
  [ -s "$f" ] || fail "$f is missing or empty"
  # Same detector as fixpoint_only.sh — anchoring to start-of-line misses the
  # `return // Failed to transpile x;` and `__yo_tN tmp = // ...` forms.
  hollow=$(bash scripts/count-transpile-failures.sh "$f" | cut -d' ' -f1)
  echo "$(basename "$f") hollow=$hollow"
  [ "$hollow" = 0 ] || fail "$f: hollow=${hollow:-none}, want 0 (a body did not transpile)"
done

if cmp -s "/tmp/${P}_emit_single.c" "/tmp/${P}_emit_chunked.c"; then
  echo "BEHAVIORAL_FIXPOINT_HOLDS: chunked-built and single-file-built compilers emit byte-identical C"
  exit 0
fi
echo "BEHAVIORAL_FIXPOINT_BROKEN: the two compilers disagree"
cmp "/tmp/${P}_emit_single.c" "/tmp/${P}_emit_chunked.c" | head -3
exit 1
