#!/usr/bin/env bash
# `yo check` of many small programs, GROUP of them in one process.
#
# The prelude is nearly all of such a check (20 of 20.4 G instructions), so a
# corpus that starts a process for each program pays for the prelude each time:
# 300 programs of tests/origins/unsound take 46 s in one process and
# 20 s EACH on their own on the same busy machine.
#
#   YO=<yo binary> bash scripts/check-programs.sh <runs.tsv>
#     runs.tsv: <program> TAB <log>, from the repository root
#   JOBS=<n>    processes at once (default 2, about 300 MB each)
#   GROUP=<n>   programs in a process (default 100); 1 = each on its own
#
# Each log gets what `yo check <program>` prints about the program, the first error
# included, and `rc=<exit code>` as its last line. A log is cut out of the
# group's output only when that says plainly how the program ended (`evaluator
# OK` and no error, or an error and no `evaluator OK`) and the process checked
# all of its programs. Every other program is checked on its own.
# The totals that a process prints at its end (`[yir]` counts) go into the log
# of its last program, so that a sum over all logs still has them.
#
# The callers check a program again on its own before they report a failure:
# only a pass may rest on a shared process.

set -uo pipefail

YO=${YO:-yo}
JOBS=${JOBS:-2}
GROUP=${GROUP:-100}
RUNS=${1:?usage: check-programs.sh <runs.tsv>}
[ -d std ] || { echo "run from the repository root" >&2; exit 2; }
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

# The errors go to stderr and the progress to stdout: unbuffered, one log has them in order.
UNBUF=
for s in stdbuf gstdbuf; do command -v $s > /dev/null && { UNBUF="$s -o0"; break; }; done
export YO UNBUF CHECK_TIMEOUT="${CHECK_TIMEOUT:-300}"
LIMIT=$(command -v timeout || command -v gtimeout || true)
export LIMIT

check_one() { # <program> <log>
  ${LIMIT:+$LIMIT $CHECK_TIMEOUT} "$YO" check "$1" --std-path ./std > "$2" 2>&1 < /dev/null
  echo "rc=$?" >> "$2"
}

check_group() { # <part of runs.tsv>
  local part=$1 n rc
  n=$(grep -c . "$part")
  if [ "$n" -gt 1 ]; then
    # shellcheck disable=SC2046
    ${LIMIT:+$LIMIT $((CHECK_TIMEOUT * 4))} $UNBUF "$YO" check $(cut -f1 "$part") --std-path ./std > "$part.log" 2>&1 < /dev/null
    rc=$?
    if [ $rc -le 1 ] && grep -qE "^check: [0-9]+/$n file\(s\) passed" "$part.log"; then
      awk -F'\t' '
        function finish() {
          if (prog == "") return
          if (ok != bad) { printf "%src=%d\n", text, bad > logs[prog]; close(logs[prog]); print prog }
          prog = ""
        }
        NR == FNR { logs[$1] = $2; next }
        /^check: parsing / && (substr($0, 16) in logs) { finish(); prog = substr($0, 16); ok = bad = 0; text = $0 "\n"; next }
        prog == "" || /^check: [0-9]+\/[0-9]+ file\(s\) passed/ { next }
        $0 == "check: " prog " — evaluator OK" { ok = 1 }
        /^error/ { bad = 1 }
        { text = text $0 "\n" }
        END { finish() }' "$part" "$part.log" > "$part.done"
    fi
  fi
  touch "$part.done"
  awk -F'\t' 'NR == FNR { done[$1] = 1; next } !($1 in done)' "$part.done" "$part" > "$part.rest"
  # an empty .done makes awk read the part as the first file
  [ -s "$part.done" ] || cp "$part" "$part.rest"
  while IFS=$'\t' read -r prog log; do check_one "$prog" "$log"; done < "$part.rest"
}
export -f check_one check_group

split -l "$GROUP" -a 4 "$RUNS" "$T/part."
printf '%s\n' "$T"/part.???? | xargs -P "$JOBS" -I{} bash -c 'check_group "$1"' _ {}
