#!/usr/bin/env bash
# Generic-bounds census (plans/reference/GENERIC_CONTRACT_MODEL.md, GCM-1c; the
# numbers GCM-2's sweep is sized with).
#
# `YO_DEBUG_GENERIC_BOUNDS=census` makes the evaluator print one stderr line per
# site where a generic body's definition-time trial uses a type variable
# (ruling 2 of the contract model):
#   [gb] class=<op|method|field|smember|ctor|conv|copy|callee>
#        verdict=<bound|missing|duck|indirect> member=<m> recv=<type>
#        bounds=<declared> via=<the bound|-> resolved=<n> direct=<0|1>
#        site=<file:line:col> owner=<file:line:col>
# A line prints once per (class, verdict, site). `missing`: no declared bound
# (nor one of its supertraits) provides the member, or does not entail the
# trait a copy or a bounded callee requires. `bound`: one does. `duck`: the
# binder is listed in a `duck(...)` clause. `resolved` is what the evaluator
# found at the site, so `bound` with `resolved=0` (classes op, method, smember,
# field) is a correctly bounded use the trial cannot resolve today.
# The census judges a site whose receiver IS a type variable (`direct=1`).
# It does not judge three kinds, which the table keeps out of its counts:
# `direct=0`, a receiver that is a type BUILT from one (`x.unwrap()` on an
# `Option(T)`: the line carries what the evaluator resolved);
# `verdict=indirect`, a type built from one passed where the callee requires a
# bound (`Option(T)` into `where(U <: Clone)`: a blanket impl decides); and a
# unary operator whose operand's type the trial had not resolved (the line
# names no type variable: `recv=` is empty).
# `site` and `owner` are relative to the cwd; `owner` is the signature whose
# trial reached the site (a nested closure's owner is the outermost trial).
# With the knob off nothing prints.
#
# This script runs `yo check` with the knob on over each target and prints, per
# target, the sites by class and verdict, and the signatures that need a bound
# (the `duck` candidates): their count and the files with the most.
#
# Usage:
#   YO=<yo binary> OUT=<dir> bash scripts/soundness/generic-bounds-census.sh [target...]
#     target: `./std`, `./src` or any directory (one `check` over it);
#     `./tests` runs every language-test file outside tests/internal and
#     tests/cli-cases with `check --test-bodies` (a plain `check` skips
#     `test(...)` bodies). Default: ./std ./src ./tests.
#   STD: the std tree the checks read (default ./std).
#   BATCH: language-test files per `check` process (default 25). One process
#     evaluates std once, so 25 files cost little more than one.
#   JOBS: processes at once (default 1; 3 is fair on a 32-core box).
#   REPORT_ONLY=1: print the table again from a finished $OUT.
# A check also trials the std modules its target imports: only the lines whose
# site lies under the target are counted.
#
# Files: $OUT/<target>.sites (the distinct lines counted), $OUT/<target>.all
# (every line), $OUT/logs/*.log, $OUT/tests.failed (one line per file whose
# check failed; `--test-bodies` has known false positives).
#
# `check ./src` peaks around 10 GB; run it on a quiet machine.

set -uo pipefail

YO=${YO:?set YO to the yo binary under test (a tree-built stage-1, not the seed)}
OUT=${OUT:?set OUT to a results directory}
STD=${STD:-./std}
JOBS=${JOBS:-1}
BATCH=${BATCH:-25}
TARGETS=${*:-./std ./src ./tests}
mkdir -p "$OUT/logs"

# run_check <name> <args...> : one check with `args`; output to
# $OUT/logs/<name>.log; sets RC and SUMMARY.
run_check() {
  local name=$1
  shift
  local log="$OUT/logs/$name.log"
  YO_DEBUG_GENERIC_BOUNDS=census "$YO" check "$@" --std-path "$STD" < /dev/null > "$log" 2>&1
  RC=$?
  SUMMARY=$(grep -aE '^check: [0-9]+/[0-9]+ file' "$log" | tail -1)
  # Gate on the exit code: on failure the summary prints first and the
  # per-file trace after.
  if [ "$RC" -ne 0 ]; then
    SUMMARY="${SUMMARY:-} FAIL: $(grep -aE '^(yo: error|error)' "$log" | head -1 | cut -c1-160)"
  fi
}

# one_batch <batch file> : `check --test-bodies` over the files it lists. A
# batch that fails is re-run one file at a time so $OUT/tests.failed names the
# files. Run under xargs.
one_batch() {
  local b=$1 name log rc
  name=$(basename "$b")
  mapfile -t files < "$b"
  run_check "tests__$name" --test-bodies "${files[@]}"
  rc=$RC
  grep -a '^\[gb\] ' "$OUT/logs/tests__$name.log" >> "$OUT/tests.all"
  if [ "$rc" -ne 0 ]; then
    for f in "${files[@]}"; do
      fname=$(echo "$f" | sed 's#/#_#g')
      run_check "tests__$fname" "$f" --test-bodies
      if [ "$RC" -ne 0 ]; then
        echo "RC=$RC $f $SUMMARY" >> "$OUT/tests.failed"
      fi
    done
  fi
}
export -f one_batch run_check
export YO OUT STD

# report <file with distinct [gb] lines> : the sites by class and verdict.
# A site is counted under each verdict it printed (a body can be trialled with
# different binders); the `missing` column is the sweep's size. Sites the
# census does not judge are counted apart and in no verdict: `built-from` (a
# type built from a type variable), `indirect` (a callee site with a compound
# argument) and `untyped` (a unary operator whose operand's type the trial
# had not resolved: the line names no type variable).
report() {
  awk '
    function val(tok,   a) { split(tok, a, "="); return a[2] }
    /^\[gb\] / {
      cls = ""; ver = ""; res = ""; dir = ""; site = ""; owner = ""; rec = "x"
      for (i = 2; i <= NF; i++) {
        if ($i ~ /^class=/) cls = val($i)
        else if ($i ~ /^verdict=/) ver = val($i)
        else if ($i ~ /^resolved=/) res = val($i)
        else if ($i ~ /^direct=/) dir = val($i)
        else if ($i ~ /^site=/) site = val($i)
        else if ($i ~ /^owner=/) owner = val($i)
        else if ($i ~ /^recv=/) rec = substr($i, 6)
      }
      key = cls SUBSEP site
      if (rec == "") {
        untyped[key] = 1
        seen[key] = 1
        next
      }
      if (ver == "indirect") ind[key] = 1
      else if (dir == "0") built[key] = 1
      else if (ver == "missing") {
        miss[key] = 1
        if (owner != "-" && owner != "") sigs[owner] = 1
      } else if (ver == "bound") {
        bnd[key] = 1
        if (res == "0" && (cls == "op" || cls == "method" || cls == "smember" || cls == "field")) unres[key] = 1
      } else if (ver == "duck") {
        dck[key] = 1
        if (owner != "-" && owner != "") ducksig[owner] = 1
      }
      seen[key] = 1
    }
    END {
      n = split("op method field smember ctor conv copy callee", classes, " ")
      printf("   %-10s %8s %8s %8s %16s %12s %10s %8s\n", "class", "missing", "bound", "duck", "bound-unresolved", "built-from", "indirect", "untyped")
      tm = tb = td = tu = tk = ti = tq = 0
      for (c = 1; c <= n; c++) {
        m = b = d = u = k = q = z = 0
        for (key in seen) {
          if (index(key, classes[c] SUBSEP) != 1) continue
          if (key in miss) m++
          if (key in bnd) b++
          if (key in dck) d++
          if (key in unres) u++
          if (key in built) k++
          if (key in ind) q++
          # Untyped only when no typed line names the site too.
          if ((key in untyped) && !(key in miss) && !(key in bnd) && !(key in dck) && !(key in built) && !(key in ind)) z++
        }
        tm += m; tb += b; td += d; tu += u; tk += k; ti += q; tq += z
        if (m + b + d + k + q + z > 0)
          printf("   %-10s %8d %8d %8d %16d %12d %10d %8d\n", classes[c], m, b, d, u, k, q, z)
      }
      printf("   %-10s %8d %8d %8d %16d %12d %10d %8d\n", "total", tm, tb, td, tu, tk, ti, tq)
      nsig = 0
      for (o in sigs) { nsig++; f = o; sub(/:[0-9]+:[0-9]+$/, "", f); file[f]++ }
      printf("   signatures with a missing-bound site (the duck candidates): %d\n", nsig)
      for (f in file) printf("%6d %s\n", file[f], f) | "sort -rn | head -12 | sed \"s/^/      /\""
      close("sort -rn | head -12 | sed \"s/^/      /\"")
      nd = 0
      for (o in ducksig) nd++
      printf("   signatures whose duck binders were tried: %d\n", nd)
    }' "$1"
}

for t in $TARGETS; do
  name=$(echo "$t" | sed 's#^\./##; s#/$##; s#/#_#g')
  # Sites are `file:line:col` relative to the cwd; a check also trials the std
  # modules its target imports, so count only the lines of the target's tree.
  prefix=$(echo "$t" | sed 's#^\./##; s#/$##')/
  all="$OUT/$name.all"
  if [ -z "${REPORT_ONLY:-}" ]; then
    : > "$all"
    if [ "$name" = "tests" ]; then
      : > "$OUT/tests.failed"
      # One check per batch of language-test files: `check` skips test(...)
      # bodies unless --test-bodies is passed, and shares one std evaluation
      # across the files of a process.
      find tests -name '*.test.yo' -not -path 'tests/internal/*' -not -path 'tests/cli-cases/*' | sort > "$OUT/tests.files"
      rm -rf "$OUT/batches"; mkdir -p "$OUT/batches"
      split -l "$BATCH" -d -a 3 "$OUT/tests.files" "$OUT/batches/b"
      xargs -P "$JOBS" -I{} bash -c 'one_batch "$1"' _ {} < <(ls "$OUT"/batches/b*)
      nfiles=$(wc -l < "$OUT/tests.files" | tr -d ' ')
      nfail=$(wc -l < "$OUT/tests.failed" | tr -d ' ')
      echo "== $t: $nfiles file(s) with --test-bodies ($BATCH per check), $nfail failed check (see $OUT/tests.failed)"
    else
      run_check "$name" "$t"
      cat "$OUT/logs/$name.log" | grep -a '^\[gb\] ' >> "$all"
      echo "== $t: RC=$RC $SUMMARY"
    fi
    grep -a " site=${prefix}" "$all" | sort -u > "$OUT/$name.sites"
  else
    echo "== $t: (REPORT_ONLY)"
  fi
  echo "   sites (class, verdict, site): $(wc -l < "$OUT/$name.sites" | tr -d ' ') (see $OUT/$name.sites)"
  report "$OUT/$name.sites"
done
