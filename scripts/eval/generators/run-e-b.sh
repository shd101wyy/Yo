#!/usr/bin/env bash
# Stage E-b's gate run of the authorship eval (plans/backlog/GENERATORS.md §9.3, merge gate
# M2), on a compiler that builds `gen` (the G-1 branch build). Arm H writes the six tasks of
# e-b/task.md as hand-written `Iterator`s, arm K as `gen` blocks, each from a one-page guide
# (e-b/guide-H.md, e-b/guide-K.md: the same worked example, lengths within 10% in words).
# Rules, tasks, grader and guide H are frozen before round 0; guide K, the diagnostics and
# `yo explain` may change between gate rounds (§9.3).
#
# One sample: a fresh `claude -p` session in an empty directory with the Write tool for its
# file and Bash only for `yo context` writes attempt 0; grade-e-b.py grades each task on its
# own with the real compiler. While a task fails, up to three repair rounds follow: a fresh
# session gets the guide, the task, its previous file and the failing tasks' diagnostics
# (e-b/repair.md) and writes the whole file again. Each round's file and grades are kept.
#
# Usage: OUT=<dir> YO=<yo binary> [YO_STD=<std dir>] [MODELS="haiku sonnet opus"] [ARMS="H K"]
#          [SAMPLES=10] [ROUNDS=3] [PARALLEL=4] [CLAUDE=claude] [YO_COMMIT=<recorded in manifest.txt>]
#          [YO_CONTEXT_PACK=<pack/context.md>] [YO_CONTEXT_DOCS=<docs/en-US>]
#          scripts/eval/generators/run-e-b.sh
# Then: python3 -I scripts/eval/generators/summarize-e-b.py <OUT> [G6 code] (E1, E2, E3).
# A sample is skipped once it has `done`; a failed or timed-out session leaves none, so a
# second invocation retries it. The sessions' `yo` is YO (a link in <OUT>/bin, first on PATH).
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
EB="${HERE}/e-b"

if [ "${1:-}" = job ]; then
  model=$2 arm=$3 sample=$4
  d="${OUT}/${model}-${arm}-${sample}"
  [ -f "${d}/done" ] && exit 0
  rm -rf "${d}"
  mkdir -p "${d}/work"
  claude_run() { # <round> <prompt file> <solution path>
    local r=$1 prompt=$2 sol=$3 t0 rc
    t0=$(date +%s)
    (cd "${d}/work" && timeout 1800 "${CLAUDE:-claude}" -p "$(cat "${prompt}")" \
      --model "${model}" --output-format json --no-session-persistence --strict-mcp-config \
      --setting-sources "" --tools "Write,Bash" \
      --allowedTools "Edit(/${sol})" "Write(/${sol})" "Bash(yo context)" "Bash(yo context:*)" \
      > "${d}/claude-${r}.json" 2> "${d}/claude-${r}.err")
    rc=$?
    echo "$((rc)) $(($(date +%s) - t0))" > "${d}/session-${r}"
    return "${rc}"
  }
  intro='You are taking part in a small authorship exercise for the Yo programming language. Follow the page and the task exactly.'
  sol="${d}/work/solution-0.yo"
  { printf '%s\n\n' "${intro}"; cat "${EB}/guide-${arm}.md"; printf '\n'; cat "${EB}/task.md"; printf '\nWrite your file to: %s\n' "${sol}"; } > "${d}/prompt-0.md"
  claude_run 0 "${d}/prompt-0.md" "${sol}" || { echo "session failed: ${d} round 0" >&2; exit 3; }
  r=0
  while :; do
    sol="${d}/work/solution-${r}.yo"
    if [ -s "${sol}" ]; then
      python3 -I "${HERE}/grade-e-b.py" "${sol}" "${d}/grade-${r}" > "${d}/grade-${r}.jsonl" 2> "${d}/grade-${r}.err"
    else
      : > "${d}/grade-${r}.jsonl"
    fi
    failing=$(python3 -I -c '
import json, sys
rows = {}
for l in open(sys.argv[1]):
    if l.strip():
        j = json.loads(l); rows[j["task"]] = j
print(" ".join(t for t in ("flatten", "runs", "chunks", "words", "merge", "ramps") if not rows.get(t, {}).get("pass")))
' "${d}/grade-${r}.jsonl")
    [ -z "${failing}" ] && break
    [ "${r}" -ge "${ROUNDS:-3}" ] && break
    prev=${sol}
    r=$((r + 1))
    sol="${d}/work/solution-${r}.yo"
    {
      printf '%s\n\n' "${intro}"
      cat "${EB}/guide-${arm}.md"
      printf '\n'
      cat "${EB}/task.md"
      printf '\n'
      cat "${EB}/repair.md"
      printf '\n## Your file\n\n```yo\n'
      if [ -s "${prev}" ]; then cat "${prev}"; else printf '// (no file was written)\n'; fi
      printf '```\n\n## The failing functions\n'
      python3 -I -c '
import json, sys
for l in open(sys.argv[1]):
    if not l.strip():
        continue
    j = json.loads(l)
    if not j["pass"]:
        print("\n### `%s`\n\n```text\n%s\n```" % (j["task"], j["diag"] or "(no diagnostic)"))
' "${d}/grade-$((r - 1)).jsonl"
      printf '\nWrite the whole corrected file to: %s\n' "${sol}"
    } > "${d}/prompt-${r}.md"
    claude_run "${r}" "${d}/prompt-${r}.md" "${sol}" || { echo "session failed: ${d} round ${r}" >&2; exit 3; }
  done
  touch "${d}/done"
  exit 0
fi

OUT="${OUT:?set OUT to a results directory outside any repository}"
YO="${YO:?set YO to the yo binary that builds gen}"
MODELS="${MODELS:-haiku sonnet opus}"
ARMS="${ARMS:-H K}"
SAMPLES="${SAMPLES:-10}"
PARALLEL="${PARALLEL:-4}"
export OUT YO ROUNDS="${ROUNDS:-3}" CLAUDE="${CLAUDE:-claude}"
[ -n "${YO_STD:-}" ] && export YO_STD
YO_ABS="$(command -v "${YO}")"
export YO="${YO_ABS}"
mkdir -p "${OUT}/bin"
ln -sf "${YO_ABS}" "${OUT}/bin/yo" # the sessions' `yo context` is this compiler's, whatever its file name
export PATH="${OUT}/bin:${PATH}"
# A binary staged outside its checkout finds no pack: pin YO_CONTEXT_PACK (and YO_CONTEXT_DOCS).
for v in YO_CONTEXT_PACK YO_CONTEXT_DOCS; do [ -n "${!v:-}" ] && export "${v?}"; done
if ! (cd "${OUT}" && yo context > "${OUT}/context.txt" 2>&1); then
  echo "\`yo context\` fails with this compiler (${OUT}/context.txt): set YO_CONTEXT_PACK and YO_CONTEXT_DOCS" >&2
  exit 2
fi
{
  echo "started $(date -Is)"
  echo "yo $("${YO}" --version 2>&1 | head -1) at ${YO}${YO_COMMIT:+, commit ${YO_COMMIT}}; std ${YO_STD:-bundled}"
  echo "models ${MODELS}; arms ${ARMS}; samples ${SAMPLES}; rounds ${ROUNDS}"
  (cd "${HERE}" && sha256sum e-b/guide-H.md e-b/guide-K.md e-b/task.md e-b/repair.md e-b/head.yo e-b/harness/*.yo grade-e-b.py grade.py run-e-b.sh)
} >> "${OUT}/manifest.txt"

for sample in $(seq 1 "${SAMPLES}"); do
  for model in ${MODELS}; do
    for arm in ${ARMS}; do
      echo "${model} ${arm} ${sample}"
    done
  done
done | xargs -P "${PARALLEL}" -L 1 bash "${HERE}/run-e-b.sh" job
echo "E-b done: ${OUT}; summarize with: python3 -I ${HERE}/summarize-e-b.py ${OUT}"
