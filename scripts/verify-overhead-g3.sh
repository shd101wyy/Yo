#!/usr/bin/env bash
# Gate G3 of plans/backlog/DEFAULT_ON_VERIFICATION.md §4: the overhead of
# default-on verification is bounded.
#
#   "on the compiler's front-end modules, a warm default-on `yo check` after a
#    one-function edit is within a stated factor of the unverified time and a
#    stated RSS"
#
# Two copies of `src/` and `std/` are made under $OUT. In the second, every
# module of the scope gets `pragma(Pragma.VerifyOrAssert);`, the mode the
# default becomes (`verify+`; S6a makes it the default with no pragma, and its
# lane then runs the unverified check with no solver instead), and a probe
# function with one solver obligation is appended to `src/lexer.yo`. Four
# `yo check` runs over the scope, each with a fresh process:
#
#   unverified  the first copy (no pragma)
#   cold        the second copy, an empty verify cache
#   warm        the second copy again, nothing changed
#   edit        the second copy after the probe function's body changed: a
#               one-function edit, whose obligation is solved again while every
#               other answer comes from the cache
#
# It prints elapsed, user+sys and peak RSS per run (and instructions:u when
# PERF names a `perf` binary) and fails when `edit` does more than
# --max-factor times the unverified run's work (instructions:u with PERF,
# else user+sys, the solver processes included), or peaks above
# --max-rss-factor times the unverified run's RSS. Both bounds are the ones
# §4 states. Linux only (GNU time).
#
#   scripts/verify-overhead-g3.sh
#   YO=./yo-candidate scripts/verify-overhead-g3.sh --out /tmp/g3
#   PERF=/path/to/perf scripts/verify-overhead-g3.sh --no-gate
#   scripts/verify-overhead-g3.sh --scope src --no-gate --keep-going
#
# --keep-going measures a run whose check fails (a refuted obligation in the
# verified copy) instead of stopping there; its rc is printed with it.
#
# Env: YO (the binary, default `yo`), PERF (optional), YO_Z3_PATH (passed
# through). The verify cache is $OUT/verify-cache (YO_VERIFY_CACHE_DIR).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
YO="${YO:-yo}"
OUT="yo-out/verify-g3"
MAX_FACTOR="1.25"
MAX_RSS_FACTOR="1.25"
GATE=1
KEEP_GOING=0
SCOPE="front-end"
MODULES=(lexer.yo token.yo parser.yo expr.yo formatter.yo)

while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT="$2"; shift 2 ;;
    --max-factor) MAX_FACTOR="$2"; shift 2 ;;
    --max-rss-factor) MAX_RSS_FACTOR="$2"; shift 2 ;;
    --no-gate) GATE=0; shift ;;
    --keep-going) KEEP_GOING=1; shift ;;
    --scope) SCOPE="$2"; shift 2 ;;
    -h|--help) sed -n '2,/^set -uo/p' "$0" | sed '$d'; exit 0 ;;
    *) echo "verify-overhead-g3: unknown option '$1'" >&2; exit 2 ;;
  esac
done

case "$SCOPE" in
  front-end) ;;
  src) MODULES=() ;;
  *) echo "verify-overhead-g3: --scope expects 'front-end' or 'src', got '$SCOPE'" >&2; exit 2 ;;
esac
[ -x /usr/bin/time ] || { echo "verify-overhead-g3: needs GNU time at /usr/bin/time" >&2; exit 2; }
case "$YO" in */*) YO="$(cd "$(dirname "$YO")" && pwd)/$(basename "$YO")" ;; esac
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
rm -rf "$OUT/plain" "$OUT/verified" "$OUT/verify-cache"
mkdir -p "$OUT/plain" "$OUT/verified"
# Each copy carries `std/` beside `src/`: the evaluator exempts the
# compiler's own tree from the binding-mutability rule by its place next to
# the std path (`is_global_mut_rule_exempt`), as in the checkout.
# The manifest and its lock go along: `src/doc/` imports the `markdown-yo`
# dependency, which resolves through the nearest `yo.toml` (run `yo install`
# first on a fresh clone).
for t in plain verified; do
  cp -R "$ROOT/src" "$OUT/$t/src"
  cp -R "$ROOT/std" "$OUT/$t/std"
  cp "$ROOT/yo.toml" "$ROOT/yo.lock" "$OUT/$t/"
done
export YO_VERIFY_CACHE_DIR="$OUT/verify-cache"

# The scope's modules, as paths under a copy's `src/`.
SCOPE_FILES=()
if [ "$SCOPE" = src ]; then
  while IFS= read -r f; do SCOPE_FILES+=("${f#"$OUT/verified/src/"}"); done < <(find "$OUT/verified/src" -name '*.yo' | sort)
else
  SCOPE_FILES=("${MODULES[@]}")
fi

# The pragma goes after the module's leading `//!` lines and blank lines.
for m in "${SCOPE_FILES[@]}"; do
  f="$OUT/verified/src/$m"
  awk 'done == 0 && !/^\/\/!/ && !/^$/ { print "pragma(Pragma.VerifyOrAssert);"; done = 1 } { print }' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
done

# The probe: one function with one obligation (`divisor-nonzero`), whose
# body the `edit` run changes.
PROBE_FILE="$OUT/verified/src/lexer.yo"
probe() {
  printf '\n/// G3 probe (scripts/verify-overhead-g3.sh).\ng3_probe :: (fn(a : u32, b : u32, requires(b > u32(%s))) -> (r : u32))(a / b);\nexport(g3_probe);\n' "$1"
}
cp "$PROBE_FILE" "$PROBE_FILE.orig"
{ cat "$PROBE_FILE.orig"; probe 3; } > "$PROBE_FILE"

run() {
  local name="$1" tree="$2"
  local paths=()
  if [ "$SCOPE" = src ]; then
    paths=("$tree/src")
  else
    for m in "${MODULES[@]}"; do paths+=("$tree/src/$m"); done
  fi
  local cmd=(/usr/bin/time -f '%e %U %S %M' -o "$OUT/$name.time")
  if [ -n "${PERF:-}" ]; then
    cmd+=("$PERF" stat -x, -e instructions:u -o "$OUT/$name.perf")
  fi
  (cd "$OUT" && "${cmd[@]}" "$YO" check "${paths[@]}" --std-path "$tree/std" > "$OUT/$name.log" 2>&1)
  local rc=$?
  if [ $rc -ne 0 ]; then
    echo "verify-overhead-g3: the $name run failed (rc=$rc)" >&2
    tail -30 "$OUT/$name.log" >&2
    [ "$KEEP_GOING" = 1 ] || exit 2
  fi
}

if [ "$SCOPE" = src ]; then
  echo "verify-overhead-g3: $YO check over src/ (${#SCOPE_FILES[@]} modules)  (out: $OUT)"
else
  echo "verify-overhead-g3: $YO check over ${MODULES[*]}  (out: $OUT)"
fi
run unverified "$OUT/plain"
run cold "$OUT/verified"
run warm "$OUT/verified"
{ cat "$PROBE_FILE.orig"; probe 4; } > "$PROBE_FILE"
run edit "$OUT/verified"

python3 - "$OUT" "$MAX_FACTOR" "$MAX_RSS_FACTOR" "$GATE" <<'EOF'
import os, sys
out, max_factor, max_rss_factor, gate = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]), sys.argv[4] == "1"
rows = {}
for name in ("unverified", "cold", "warm", "edit"):
    elapsed, user, system, rss_kb = open(os.path.join(out, name + ".time")).read().split()[-4:]
    instr = None
    perf = os.path.join(out, name + ".perf")
    if os.path.exists(perf):
        for line in open(perf):
            parts = line.strip().split(",")
            if len(parts) > 2 and parts[2].startswith("instructions") and parts[0].isdigit():
                instr = int(parts[0])
    rows[name] = (float(elapsed), float(user) + float(system), int(rss_kb) / 1024, instr)
# The factor is measured in instructions when `perf` ran, else in CPU time
# (user+sys, the solver processes included): both count the work, and
# neither moves with the machine's other load the way elapsed time does.
by_instr = all(r[3] is not None for r in rows.values())
def work(r):
    return r[3] if by_instr else r[1]
base = work(rows["unverified"])
unit = "instructions:u" if by_instr else "user+sys"
print(f"  {'run':<11} {'elapsed':>9} {'user+sys':>9} {'peak RSS':>10} {'instructions:u':>15} {'factor':>7}")
for name, r in rows.items():
    instr = f"{r[3] / 1e9:,.1f} G" if r[3] is not None else "-"
    print(f"  {name:<11} {r[0]:8.1f}s {r[1]:8.1f}s {r[2]:7.0f} MB {instr:>15} {work(r) / base:6.3f}x")
factor = work(rows["edit"]) / base
rss = rows["edit"][2]
rss_factor = rss / rows["unverified"][2]
ok = factor <= max_factor and rss_factor <= max_rss_factor
print(f"verify-overhead-g3: G3 {'holds' if ok else 'FAILS'}: edit/unverified {factor:.3f}x in {unit} (bound {max_factor}x), peak RSS {rss:.0f} MB, {rss_factor:.3f}x (bound {max_rss_factor}x)")
sys.exit(0 if ok or not gate else 1)
EOF
