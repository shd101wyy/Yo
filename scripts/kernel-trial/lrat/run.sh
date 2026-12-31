#!/usr/bin/env bash
# How fast a kernel evaluates a certificate of a SAT solver (plans/backlog/PROOF_KERNEL.md §11.8, second measurement).
#
#   LEAN_HOME=<Lean 4.38.0-rc1> scripts/kernel-trial/lrat/run.sh <yo> <goal:width>...
#
# For each goal: the size of its certificate, the time of Lean's kernel, then what `yo kernel check` says of the export with
# its instructions (when `perf` is there), and of the same export with one clause altered, which must be refused.
# `base` is the soundness theorem of the checker alone, which is in every export: subtract it.
set -euo pipefail
here=$(cd "$(dirname "$0")/../../lean-slice" && pwd); lrat=$(cd "$(dirname "$0")" && pwd)
yo=$(realpath "${1:?usage: run.sh <yo> <goal:width>...}"); shift
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
. "$here/toolchain.sh"
LEAN_PATH="$work/lib:$(lean --print-libdir)"; export LEAN_PATH WORK="$work" CERTS="$*"
(cd "$lrat" && lean -o "$work/lib/Yo/Rup.olean" Rup.lean && lean -o "$work/lib/Certs.olean" Certs.lean)
check() { # check <export> <label>
  local p=(); command -v perf > /dev/null && p=(perf stat -e instructions:u -x, -o "$work/perf")
  local rc=0; "${p[@]}" "$yo" kernel check "$1" --axioms propext,Quot.sound,Classical.choice > "$work/said" 2>&1 || rc=$?
  echo "$2: exit $rc, $(head -1 "$work/said" | sed "s|$work/||" | cut -c1-70), $([ ${#p[@]} = 0 ] || grep -oE '^[0-9]+' "$work/perf") instructions"
}
leanexport Certs -- Yo.Rup.check_sound > "$work/base.ndjson"; check "$work/base.ndjson" base
for goal in "$@"; do
  t=${goal/:/}; leanexport Certs -- "Rec.$t" Yo.Rup.check_sound > "$work/$t.ndjson"; check "$work/$t.ndjson" "$t"
  # The longest numeral of the export is the mask of a clause: one more literal, or one less.
  python3 -I - "$work/$t.ndjson" "$work/altered.ndjson" <<'P'
import re, sys
lines = open(sys.argv[1]).read().split("\n")
at = max((i for i, l in enumerate(lines) if '"natVal"' in l), key=lambda i: len(lines[i]))
n = re.search(r'"natVal":"(\d+)"', lines[at]).group(1)
lines[at] = lines[at].replace(n, str(int(n) ^ (1 << (int(n).bit_length() // 2))))
open(sys.argv[2], "w").write("\n".join(lines))
P
  check "$work/altered.ndjson" "$t altered"
done
