#!/usr/bin/env bash
# Stage E-b's gate run of the authorship eval (plans/reference/GENERATORS.md §9.3, merge gate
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
#          [YO_CONTEXT_PACK=<pack/context.md>] [YO_CONTEXT_DOCS=<docs/en-US>] [EB_KIT=<kit dir>]
#          scripts/eval/generators/run-e-b.sh
# Then: python3 -I scripts/eval/generators/summarize-e-b.py <OUT> [G6 code] (E1, E2, E3).
# A sample is skipped once it has `done`; a failed or timed-out session leaves none, so a
# second invocation retries it. The sessions' `yo` is YO (a link in <OUT>/bin, first on PATH).
#
# EB_KIT picks the kit: e-b/ (the gate run's six tasks, the default) or scope/ (the scope
# run's nine, §9.3 "The scope run"); the kit's tasks.txt, if any, lists its tasks.
#
# An author that is not a `claude -p` session (an agent driving the run by hand) steps one
# sample with `run-e-b.sh manual <model> <arm> <sample>` (OUT, YO and EB_KIT set): the first
# call writes prompt-0.md; each later call grades the newest solution-<r>.yo the author
# wrote, then either writes prompt-<r+1>.md (the same repair prompt a session gets) or
# marks the sample done. The prompts, files and grades are laid out as a session's are.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
EB="$(cd "${EB_KIT:-${HERE}/e-b}" && pwd)"
export EB_KIT="${EB}" # the grader reads the same kit
TASKS="flatten runs chunks words merge ramps"
[ -f "${EB}/tasks.txt" ] && TASKS="$(tr '\n' ' ' < "${EB}/tasks.txt")"
intro='You are taking part in a small authorship exercise for the Yo programming language. Follow the page and the task exactly.'

write_prompt0() { # <dir>: the first round's prompt
  local d=$1
  { printf '%s\n\n' "${intro}"; cat "${EB}/guide-${arm}.md"; printf '\n'; cat "${EB}/task.md"; printf '\nWrite your file to: %s\n' "${d}/work/solution-0.yo"; } > "${d}/prompt-0.md"
}

grade_round() { # <dir> <round>: grades solution-<round>.yo; prints the failing tasks
  local d=$1 r=$2 sol="$1/work/solution-$2.yo"
  if [ -s "${sol}" ]; then
    python3 -I "${HERE}/grade-e-b.py" "${sol}" "${d}/grade-${r}" > "${d}/grade-${r}.jsonl" 2> "${d}/grade-${r}.err"
  else
    : > "${d}/grade-${r}.jsonl"
  fi
  python3 -I -c '
import json, sys
rows = {}
for l in open(sys.argv[1]):
    if l.strip():
        j = json.loads(l); rows[j["task"]] = j
print(" ".join(t for t in sys.argv[2].split() if not rows.get(t, {}).get("pass")))
' "${d}/grade-${r}.jsonl" "${TASKS}"
}

write_repair_prompt() { # <dir> <round>: the prompt of repair round <round>, from round <round>-1
  local d=$1 r=$2 prev="$1/work/solution-$(($2 - 1)).yo"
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
    printf '\nWrite the whole corrected file to: %s\n' "${d}/work/solution-${r}.yo"
  } > "${d}/prompt-${r}.md"
}

if [ "${1:-}" = manual ]; then
  model=$2 arm=$3 sample=$4
  : "${OUT:?set OUT}" "${YO:?set YO}"
  export YO
  d="${OUT}/${model}-${arm}-${sample}"
  [ -f "${d}/done" ] && { echo "done: ${d}"; exit 0; }
  if [ ! -f "${d}/prompt-0.md" ]; then
    mkdir -p "${d}/work"
    write_prompt0 "${d}"
    echo "prompt: ${d}/prompt-0.md"
    exit 0
  fi
  r=0
  while [ -f "${d}/grade-${r}.jsonl" ]; do r=$((r + 1)); done
  failing=$(grade_round "${d}" "${r}")
  echo "round ${r} failing: ${failing:-none}"
  if [ -z "${failing}" ] || [ "${r}" -ge "${ROUNDS:-3}" ]; then
    touch "${d}/done"
    echo "done: ${d}"
  else
    write_repair_prompt "${d}" "$((r + 1))"
    echo "prompt: ${d}/prompt-$((r + 1)).md"
  fi
  exit 0
fi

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
  sol="${d}/work/solution-0.yo"
  write_prompt0 "${d}"
  claude_run 0 "${d}/prompt-0.md" "${sol}" || { echo "session failed: ${d} round 0" >&2; exit 3; }
  r=0
  while :; do
    failing=$(grade_round "${d}" "${r}")
    [ -z "${failing}" ] && break
    [ "${r}" -ge "${ROUNDS:-3}" ] && break
    r=$((r + 1))
    sol="${d}/work/solution-${r}.yo"
    write_repair_prompt "${d}" "${r}"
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
  echo "kit ${EB}; tasks ${TASKS}"
  (cd "${EB}" && sha256sum guide-H.md guide-K.md task.md repair.md head.yo harness/*.yo)
  (cd "${HERE}" && sha256sum grade-e-b.py grade.py run-e-b.sh)
} >> "${OUT}/manifest.txt"

for sample in $(seq 1 "${SAMPLES}"); do
  for model in ${MODELS}; do
    for arm in ${ARMS}; do
      echo "${model} ${arm} ${sample}"
    done
  done
done | xargs -P "${PARALLEL}" -L 1 bash "${HERE}/run-e-b.sh" job
echo "E-b done: ${OUT}; summarize with: python3 -I ${HERE}/summarize-e-b.py ${OUT}"
