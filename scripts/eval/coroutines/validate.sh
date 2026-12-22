#!/usr/bin/env bash
# The eval arm's tasks (plans/reference/COROUTINES.md §9, row 3): three push programs (task.md),
# each a PRODUCER the caller resumes and a CONSUMER that drives it. Arm S writes the producer as
# a state struct implementing `Coroutine(R)` by hand (guide-S.md); arm C writes it as a `coro`
# (guide-C.md). The consumers are the same protocol in both arms. The arm runs as stage E-a
# does (scripts/eval/generators/run-e-a.sh: one attempt, `yo context` only), on a C-1 build.
#
# The grader of that run grades each task three ways, reusing the dependency-closure split
# of scripts/eval/generators/grade.py: WHOLE (the model's producer and consumer), PRODUCER
# (the model's producer driven by the reference consumer), and CONSUMER (the reference
# producer of the same arm driven by the model's consumer). COROUTINES §9 expects the errors
# on the consumer side, so the consumer grade is reported apart.
#
# This script checks the references and records the expected output: each reference with
# each harness compiles, runs and prints expected/<task>.txt (RECORD=1 writes it). ref-S runs
# on any compiler (coro-prelude.yo supplies the trait when the prelude lacks it); ref-C needs
# a C-1 build.
#
# Usage (from the repository root): [YO=yo] [ARM=S|C] [RECORD=1] bash scripts/eval/coroutines/validate.sh
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
YO="${YO:-yo}"
ARM="${ARM:-S}"
OUT="$(mktemp -d)"
trap 'rm -rf "${OUT}"' EXIT
prelude=""
if ! "${YO}" context Coroutine > /dev/null 2>&1; then prelude="${HERE}/coro-prelude.yo"; fi
fail=0
for task in decoder handshake controller; do
  src="${OUT}/${task}.yo"
  cat ${prelude:+"${prelude}"} "${HERE}/ref-${ARM}.yo" "${HERE}/harness/${task}.yo" > "${src}"
  if ! "${YO}" compile "${src}" -o "${OUT}/${task}" > "${OUT}/${task}.log" 2>&1; then
    echo "FAIL ${ARM} ${task}: $(grep -m1 '^error' "${OUT}/${task}.log")"
    fail=$((fail + 1))
    continue
  fi
  "${OUT}/${task}" > "${OUT}/${task}.txt" 2>&1
  exp="${HERE}/expected/${task}.txt"
  if [ -n "${RECORD:-}" ]; then
    mkdir -p "${HERE}/expected"
    cp "${OUT}/${task}.txt" "${exp}"
  fi
  if cmp -s "${OUT}/${task}.txt" "${exp}"; then
    echo "ok ${ARM} ${task}"
  else
    echo "FAIL ${ARM} ${task}: output differs from ${exp}"
    fail=$((fail + 1))
  fi
done
[ "${fail}" -eq 0 ]
