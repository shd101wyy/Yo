#!/bin/bash
# checkout-path-work.sh <repo> <commit> <libc-linked yo binary> <alloc_count.so> <work dir>
#
# Shows that `check src/main.yo`'s work follows the directory of the CHECKED tree
# (issues/2026-12-19-the-evaluators-work-follows-the-checkout-path-module-keys-are-absolute-file-strings.md).
# One tree (`git archive <commit>` of <repo>) is laid out in five directories and ONE compiler binary
# runs scripts/bootstrap/eval_work_ratchet.sh from each, in parallel: one core, about 3 GB and 15 to
# 20 minutes each when the tree is the compiler's.
#
#   a43, b43, c43   the same length, names that differ in their letters (a letter effect)
#   a55, a67        the name of a43 made longer (a length effect)
#
# The length of each path is printed: it is len(<work dir>) + 1 + len(name). With
# <work dir> = ~/Workspace/Yo-wt/pk they are 43, 55 and 67 characters; 43 is the length of the
# checkout the instruction baseline of memory-ratchet.tsv was recorded in.
#
#   <repo>            a checkout of this repository; read with `git archive` only
#   <commit>          the tree to measure
#   <yo binary>       a stage-2 build of that tree which imports malloc dynamically: its stage 1's
#                     `compile src/main.yo --optimize 2 --emit-c` output, compiled with
#                     `clang -O2 -I scripts/bootstrap/libc_mimalloc` (as CI's work leg does)
#   <alloc_count.so>  cc -O2 -shared -fPIC -o alloc_count.so scripts/bootstrap/alloc_count.c
#   <work dir>        an existing directory for the five copies (the tree five times)
#
# Needs `cc` on PATH (the ratchet builds its instruction counter). Takes one ordinary heavy-lock slot.
set -u
REPO=${1:?usage: checkout-path-work.sh <repo> <commit> <yo binary> <alloc_count.so> <work dir>}
COMMIT=${2:?usage: checkout-path-work.sh <repo> <commit> <yo binary> <alloc_count.so> <work dir>}
BIN=$(readlink -f "${3:?usage: checkout-path-work.sh <repo> <commit> <yo binary> <alloc_count.so> <work dir>}")
SHIM=$(readlink -f "${4:?usage: checkout-path-work.sh <repo> <commit> <yo binary> <alloc_count.so> <work dir>}")
W=$(readlink -f "${5:?usage: checkout-path-work.sh <repo> <commit> <yo binary> <alloc_count.so> <work dir>}")
[ -x "$BIN" ] || { echo "no binary: $BIN" >&2; exit 2; }
[ -f "$SHIM" ] || { echo "no $SHIM" >&2; exit 2; }
[ -d "$W" ] || { echo "no work dir: $W" >&2; exit 2; }
command -v cc >/dev/null || { echo "cc is not on PATH; the ratchet's instruction leg would be skipped" >&2; exit 2; }
git -C "$REPO" cat-file -e "$COMMIT^{commit}" || { echo "$COMMIT is not a commit of $REPO" >&2; exit 2; }

# label=name
COPIES="a43=aaaaaaaaa b43=bbbbbbbbb c43=ccccccccc a55=aaaaaaaaaaaaaaaaaaaaa a67=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"

cd "$REPO" && source scripts/heavy-lock.sh && heavy_take "checkout-path-work.sh: five ratchet runs"
echo "commit $COMMIT  binary $(sha256sum "$BIN" | cut -c1-64)"
echo "start $(date '+%F %T')"
for c in $COPIES; do
  name=${c#*=}
  rm -rf "$W/$name"; mkdir -p "$W/$name"
  git -C "$REPO" archive "$COMMIT" | tar -x -C "$W/$name"
done

run() { # run <label> <name>
  local d="$W/$2" log="$W/$1.log" rc
  (cd "$d" && REPEAT=1 bash scripts/bootstrap/eval_work_ratchet.sh "$BIN" "$SHIM") > "$log" 2>&1
  rc=$?
  printf '%-4s %2d chars  rc=%d  allocation calls %s  instructions:u %s\n' "$1" "${#d}" "$rc" \
    "$(grep -o 'allocation calls (malloc[^)]*): [0-9]*' "$log" | grep -o '[0-9]*$')" \
    "$(grep -o 'instructions:u: [0-9]*' "$log" | grep -o '[0-9]*$')"
}
for c in $COPIES; do run "${c%%=*}" "${c#*=}" & done
wait
echo "end $(date '+%F %T')  logs: $W/<label>.log"
heavy_drop
