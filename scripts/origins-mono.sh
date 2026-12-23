#!/usr/bin/env bash
# The differential gate for a change to the origin rules: every program that the
# develop compiler refuses with an origins code and the branch's accepts.
# An accepted program that develop refused is either a hole the branch opened or
# a right program it now takes; each line of the output is one or the other, and
# is classified by hand (a right one gets a sanitizer run).
#
# Usage (from the repository root):
#   DEV=<develop yo> DEV_STD=<its std> YO=<branch yo> [SHARD=<i>/<n>] \
#     bash scripts/origins-mono.sh <file or directory>...
# A directory means its *.yo files, not its subdirectories'. `// expect:` headers
# are printed, not trusted. Exit 1 when a line was printed.
set -uo pipefail
export YO_MAIN_STACK_MB=${YO_MAIN_STACK_MB:-4096}
YO=${YO:?} DEV=${DEV:?} DEV_STD=${DEV_STD:?}
i=${SHARD:-0/1}; n=${i#*/}; i=${i%/*}

# The first error's code, `none` without an error, `crash` for no verdict.
# Not the exit code: `yo check` also fails for "has no written spec".
verdict() { # <yo> <std> <file>
  local out rc
  out=$("$1" check "$3" --std-path "$2" 2>&1); rc=$?
  if printf '%s\n' "$out" | grep -q '^error'; then
    printf '%s\n' "$out" | grep -m1 '^error' | grep -oE '^error\[E[0-9]+' | grep -oE 'E[0-9]+' || echo ERR
  elif [ $rc -gt 1 ] || ! printf '%s\n' "$out" | grep -q 'evaluator OK'; then echo crash
  else echo none; fi
}

files=()
for a in "$@"; do if [ -d "$a" ]; then files+=("$a"/*.yo); else files+=("$a"); fi; done
k=0 refused=0 lost=0 crashed=0
for f in "${files[@]}"; do
  k=$((k + 1)); [ $(((k - 1) % n)) -eq "$i" ] || continue
  d=$(verdict "$DEV" "$DEV_STD" "$f")
  [ "$d" = crash ] && { crashed=$((crashed + 1)); echo "CRASH develop $f"; }
  case "$d" in E0908 | E0909 | E0910 | E0911 | E0912 | E0923 | E0927) ;; *) continue ;; esac
  refused=$((refused + 1))
  b=$(verdict "$YO" ./std "$f")
  case "$b" in
    none) lost=$((lost + 1)); echo "LOST $f develop=$d branch=accept header=$(sed -n '1s,^// expect: ,,p' "$f")" ;;
    crash) crashed=$((crashed + 1)); echo "CRASH branch $f" ;;
  esac
done
echo "origins mono ($i/$n): $refused refused by develop, $lost of them accepted here, $crashed without a verdict"
[ "$lost" -eq 0 ] && [ "$crashed" -eq 0 ]
