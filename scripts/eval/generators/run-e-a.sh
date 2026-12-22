#!/usr/bin/env bash
# Stage E-a of the authorship eval (plans/reference/GENERATORS.md §9.3): arm H writes the
# four tasks as hand-written `Iterator`s, arm K as `gen` blocks, each from a one-page guide
# (guide-H.md, guide-K.md) and the task (task.md). Arm K runs on a released compiler through
# prepass.py and the eager shim gen-shim.yo, so this stage cannot see G6, the box rule or
# laziness; stage E-b, on a G-1 build, decides.
#
# One attempt per sample, strictly one at a time: a fresh `claude -p` session in an empty
# directory, with the Write tool for the solution file and Bash only for `yo context`.
# Every run logs its model, wall time and tokens; grade.py grades each task on its own.
# The batch stops at the first run that fails or times out (no retries).
#
# Usage: OUT=<dir> [MODELS="haiku sonnet opus"] [ARMS="H K"] [SAMPLES=10] [YO=yo]
#          scripts/eval/generators/run-e-a.sh
# Results: $OUT/runs.tsv (one line per run) and $OUT/grades.tsv (one line per run and task).
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="${OUT:?set OUT to an empty results directory outside any repository}"
MODELS="${MODELS:-haiku sonnet opus}"
ARMS="${ARMS:-H K}"
SAMPLES="${SAMPLES:-10}"
export YO="${YO:-yo}"
mkdir -p "${OUT}"
[ -f "${OUT}/runs.tsv" ] || printf 'model\tarm\tsample\trc\tseconds\tinput_tokens\toutput_tokens\tcache_read\tcost_usd\tsolution\n' > "${OUT}/runs.tsv"
[ -f "${OUT}/grades.tsv" ] || printf 'model\tarm\tsample\ttask\tparse\tcheck\tcompile\toutput\tpass\tlines\tcodes\n' > "${OUT}/grades.tsv"

for sample in $(seq 1 "${SAMPLES}"); do
  for model in ${MODELS}; do
    for arm in ${ARMS}; do
      d="${OUT}/${model}-${arm}-${sample}"
      [ -f "${d}/done" ] && continue
      rm -rf "${d}"
      mkdir -p "${d}/work"
      sol="${d}/work/solution.yo"
      {
        printf 'You are taking part in a small authorship exercise for the Yo programming language. Follow the page and the task exactly.\n\n'
        cat "${HERE}/guide-${arm}.md"
        printf '\n'
        cat "${HERE}/task.md"
        printf '\nWrite your file to: %s\n' "${sol}"
      } > "${d}/prompt.md"
      t0=$(date +%s)
      (cd "${d}/work" && timeout 1200 claude -p "$(cat "${d}/prompt.md")" \
        --model "${model}" --output-format json --no-session-persistence --strict-mcp-config \
        --setting-sources "" --tools "Write,Bash" \
        --allowedTools "Edit(/${sol})" "Write(/${sol})" "Bash(yo context)" "Bash(yo context:*)" "Bash(~/.local/bin/yo context:*)" \
        > "${d}/claude.json" 2> "${d}/claude.err")
      rc=$?
      secs=$(($(date +%s) - t0))
      usage=$(python3 -I -c '
import json, sys
try:
    j = json.load(open(sys.argv[1]))
except Exception:
    print("-\t-\t-\t-"); sys.exit()
u = j.get("usage", {})
print("%s\t%s\t%s\t%s" % (u.get("input_tokens", "-"), u.get("output_tokens", "-"), u.get("cache_read_input_tokens", "-"), j.get("total_cost_usd", "-")))
' "${d}/claude.json")
      has=no
      [ -s "${sol}" ] && has=yes
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "${model}" "${arm}" "${sample}" "${rc}" "${secs}" "${usage}" "${has}" >> "${OUT}/runs.tsv"
      if [ "${rc}" -ne 0 ]; then
        echo "stopping: ${model} ${arm} ${sample} exited ${rc} after ${secs}s (see ${d}/claude.err)" >&2
        exit 3
      fi
      if [ "${has}" = yes ]; then
        python3 -I "${HERE}/grade.py" "${arm}" "${sol}" "${d}/grade" > "${d}/grade.jsonl" 2> "${d}/grade.err"
      else
        : > "${d}/grade.jsonl"
      fi
      python3 -I -c '
import json, sys
model, arm, sample, path = sys.argv[1:5]
rows = [json.loads(l) for l in open(path) if l.strip()]
tasks = {r["task"]: r for r in rows}
for t in ("flatten", "runs", "in-order", "chunks"):
    r = tasks.get(t, {})
    f = lambda k: "1" if r.get(k) else "0"
    print("\t".join([model, arm, sample, t, f("parse"), f("check"), f("compile"), f("output"), f("pass"), str(r.get("lines", 0)), ",".join(r.get("codes", [])) or "-"]))
' "${model}" "${arm}" "${sample}" "${d}/grade.jsonl" >> "${OUT}/grades.tsv"
      touch "${d}/done"
    done
  done
done
echo "E-a done: ${OUT}/runs.tsv, ${OUT}/grades.tsv"
