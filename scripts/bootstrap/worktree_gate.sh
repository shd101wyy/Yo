#!/bin/bash
# worktree_gate.sh — a checkout costs the same wherever it is, and does not
# build again what another one built (plans/backlog/COMPILE_TIME.md §5.5).
#
#   bash scripts/bootstrap/worktree_gate.sh [--small] <yo binary> [<alloc_count.so>|--no-count]
#
# Puts this tree into two directories, one with a much longer path. The project
# is `scripts/build-site.yo` (std, this project and a fetched package), once a
# day in CI, or with --small the one of the CLI case
# `shared-build-in-another-checkout` (std, two modules, a C header), on every
# develop push. Fails unless
#   1. `check` costs the same in both: instructions and peak memory within
#      TOL_PCT (1%),
#   2. the C is the same, byte for byte, and also when the file is named by its
#      absolute path,
#   3. the second directory gets the first one's build from the shared cache,
#   4. after an edit there, the build is the one a build without any cache gives,
#   5. (not with --small) std, which lies in the project here, is checked as std
#      and not as a part of the project.
# The instructions are counted by insn_count.c. Where the machine has no counter
# (GitHub's runners), alloc_count.so counts the allocation calls instead, and
# their bytes within BYTES_TOL_PCT (5%): a longer path is a longer text wherever
# one is kept (+1.7% with 70 letters more, 2026-12-28). The binary must then call
# the C library's malloc (eval_work_ratchet.sh says how it is built). --no-count compares the peak
# memory only.
#
# The compiler's own cache directory is a new one, so nothing outside is read
# or changed but the fetched package, which is copied.
set -u
SMALL=; [ "${1:-}" = --small ] && { SMALL=1; shift; }
BIN=$(realpath "${1:?usage: worktree_gate.sh [--small] <yo binary> [<alloc_count.so>|--no-count]}")
SHIM=${2:-}
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)
TOL_PCT=${TOL_PCT:-1}
BYTES_TOL_PCT=${BYTES_TOL_PCT:-5}
if [ -n "$SMALL" ]; then
  ENTRY=small/main.yo EDITED=small/lib.yo EDIT='s/i32(2)/i32(3)/' SAYS='10 3'
  OPTIONS=(-I small/include)
else
  # build-site says the edited text when it runs where there is no documentation.
  ENTRY=scripts/build-site.yo EDITED=$ENTRY EDIT='s/build-site: error: /build-site: edited: /' SAYS='build-site: edited: '
  OPTIONS=()
fi
T=$(mktemp -d "${TMPDIR:-/tmp}/worktree-gate.XXXXXX")
# The copied packages are read-only, as the store keeps them.
trap 'chmod -R u+w "$T"; rm -rf "$T"' EXIT
A=$T/a
B=$T/the-same-tree-in-a-directory-with-a-much-longer-name/and-one-level-more
failed=0
fail() { echo "worktree_gate: FAIL: $*"; failed=1; }
stop() { echo "worktree_gate: FAIL: $*"; exit 1; }

mkdir -p "$T/cache" "$A" "$B"
if [ -z "$SMALL" ]; then
  STORE="$("$BIN" cache path)/store"
  [ -d "$STORE" ] || stop "no fetched packages in $STORE: run \`yo install\` first"
  cp -R "$STORE" "$T/cache/store"
fi
export YO_CACHE_DIR=$T/cache
# With the image of std a small program is made again, not copied (COMPILE_TIME.md §5.10).
export YO_IMAGE=off
for d in "$A" "$B"; do
  (cd "$ROOT" && git ls-files -z -- src std scripts yo.toml yo.lock unsafe-baseline.tsv spec-baseline.tsv | tar --null -T - -cf -) | tar -C "$d" -xf - || stop "cannot copy the tree"
  [ -z "$SMALL" ] || cp -R "$ROOT/tests/cli-cases/shared-build-in-another-checkout/fixture/a" "$d/small" || stop "cannot copy the small project"
done

# --- 1. The cost of a check -------------------------------------------------
COUNT=
if [ "$SHIM" = --no-count ]; then
  COUNT=nothing
elif [ "$(uname -s)" = Linux ] && cc -O2 -o "$T/insn_count" "$HERE/insn_count.c" 2> /dev/null && "$T/insn_count" - true 2> /dev/null; then
  COUNT=instructions
elif [ -n "$SHIM" ]; then
  COUNT=allocations
else
  stop "no instruction counter here: give alloc_count.so and a binary that calls the C library's malloc"
fi
# The peak is to be what the compiler holds, not where its allocator put it: mimalloc returns a hole some seconds
# later by the clock, and whether a large block falls into a hole or beside it depends on every address before it. The same 333
# blocks of half a megabyte and more gave 580,388 and 597,088 KB in two directories, one block of 16 MB apart
# (issues/fixed/2027-01-01-the-worktree-gate-measures-where-the-allocator-put-a-block.md). So holes go back at
# once, without huge pages: 539,384 to 539,756 KB in three.
export MIMALLOC_PURGE_DELAY=0 MIMALLOC_ALLOW_THP=0
# Address space randomisation moves the peak a little.
FIXED=; command -v setarch > /dev/null && setarch -R true 2> /dev/null && FIXED="setarch -R"
# measure <directory> <name>: writes the count and the peak memory in KB to $T/<name>.count and .rss
measure() {
  cd "$1" || stop "no $1"
  local peak='import os,resource,subprocess,sys
r=subprocess.call(sys.argv[2:]); open(sys.argv[1],"w").write(str(resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss)); sys.exit(r)'
  if [ $COUNT = instructions ]; then
    "$T/insn_count" "$T/$2.raw" python3 -c "$peak" "$T/$2.rss" $FIXED "$BIN" check "$ENTRY" --std-path ./std > "$T/$2.log" 2>&1 || { tail -20 "$T/$2.log"; stop "check failed in $1"; }
    cut -d, -f1 "$T/$2.raw" > "$T/$2.count"
  elif [ $COUNT = nothing ]; then
    python3 -c "$peak" "$T/$2.rss" $FIXED "$BIN" check "$ENTRY" --std-path ./std > "$T/$2.log" 2>&1 || { tail -20 "$T/$2.log"; stop "check failed in $1"; }
  else
    YO_ALLOC_COUNT_OUT="$T/$2.raw" LD_PRELOAD="$SHIM" python3 -c "$peak" "$T/$2.rss" $FIXED "$BIN" check "$ENTRY" --std-path ./std > "$T/$2.log" 2>&1 || { tail -20 "$T/$2.log"; stop "check failed in $1"; }
    # The compiler is the process with the most calls.
    tr ' ' '\n' < "$T/$2.raw" | awk -F= -v calls="$T/$2.count" -v bytes="$T/$2.bytes" '
      $1 == "malloc" || $1 == "calloc" || $1 == "realloc" || $1 == "aligned" { n += $2 }
      $1 == "bytes" { if (n > m) { m = n; b = $2 } n = 0 }
      END { printf "%.0f\n", m > calls; printf "%.0f\n", b > bytes }'
  fi
}
# within <what> <a> <b> <least> [<step>]: the two numbers are real and differ by at most TOL_PCT, or by <step>
within() {
  awk -v w="$1" -v a="$2" -v b="$3" -v least="$4" -v step="${5:-0}" -v tol="$TOL_PCT" 'BEGIN {
    if (a + 0 < least || b + 0 < least) { printf "worktree_gate: FAIL: %s: %s and %s are no measurement\n", w, a, b; exit 1 }
    d = (b - a) * 100 / a; printf "worktree_gate: %s: %s and %s (%+.2f%%)\n", w, a, b, d
    exit !((d <= tol && d >= -tol) || (b - a <= step && a - b <= step)) }' || fail "$1 depends on the directory"
}
measure "$A" a
measure "$B" b
[ $COUNT = nothing ] || within "$COUNT of check" "$(cat "$T/a.count")" "$(cat "$T/b.count")" 100000
[ $COUNT != allocations ] || TOL_PCT=$BYTES_TOL_PCT within "bytes allocated by check" "$(cat "$T/a.bytes")" "$(cat "$T/b.bytes")" 1000000
# With the C library's malloc the peak has a step of about 2 MB, which is 1% of the small project's: a length of path can
# fall on either side of it (measured 2026-12-28 with nine lengths: eight at 182.5 to 183.8 MB, one at 185.5 MB). Two
# are allowed.
within "peak memory of check in KB" "$(cat "$T/a.rss")" "$(cat "$T/b.rss")" 10000 4096

# --- 2. The C ---------------------------------------------------------------
emit() { # <directory> <entry> <file>
  (cd "$1" && "$BIN" compile "$2" --std-path ./std --skip-c-compiler --backend c --emit-c-to "$3") > "$3.log" 2>&1 || { tail -20 "$3.log"; stop "no C in $1"; }
  [ -s "$3" ] || stop "no C in $1"
}
emit "$A" "$ENTRY" "$T/a.c"
emit "$B" "$ENTRY" "$T/b.c"
emit "$B" "$B/$ENTRY" "$T/b-abs.c"
for c in b b-abs; do
  if cmp -s "$T/a.c" "$T/$c.c"; then
    echo "worktree_gate: the C is the same ($c, $(wc -c < "$T/$c.c") bytes)"
  else
    diff "$T/a.c" "$T/$c.c" | head -10
    fail "$(diff "$T/a.c" "$T/$c.c" | grep -c '^[<>]') lines of the C differ ($c)"
  fi
done

# --- 3. The second checkout does not build ----------------------------------
OTHER_LDFLAGS=$(printf '%s' "${NIX_LDFLAGS:-}" | sed "s|-rpath ${out:-none}/lib||")
build() { # <directory> <log> <options>: says `cached` or `made`
  local d=$1 log=$2; shift 2
  # Each checkout has its own `nix develop`, which names it to the linker.
  (cd "$d" && ${NIX_LDFLAGS:+env "out=$d/outputs/out" "NIX_LDFLAGS=-rpath $d/outputs/out/lib $OTHER_LDFLAGS"} "$BIN" compile "$ENTRY" --std-path ./std ${OPTIONS[@]+"${OPTIONS[@]}"} --emit-chunks 4 -o program "$@") > "$log" 2>&1 || { tail -20 "$log" >&2; echo failed; return; }
  if grep -q '^Copied the same build' "$log"; then echo cached; else echo made; fi
}
expect() { # <what> <expected> <got>
  if [ "$2" = "$3" ]; then echo "worktree_gate: $1: $3"; else fail "$1: $3, not $2"; fi
}
expect "the first build" made "$(build "$A" "$T/build-a.log")"
start=$(date +%s)
expect "the same build in the other directory" cached "$(build "$B" "$T/build-b.log")"
echo "worktree_gate: it took $(($(date +%s) - start)) s"
cmp -s "$A/program" "$B/program" || fail "the two programs differ"

# --- 4. An edit -------------------------------------------------------------
sed "$EDIT" "$B/$EDITED" > "$T/edited.yo" && cp "$T/edited.yo" "$B/$EDITED"
cmp -s "$A/$EDITED" "$B/$EDITED" && stop "the edit changed nothing"
expect "the build after an edit" made "$(build "$B" "$T/build-edit.log")"
echo "worktree_gate: after the edit, $(grep '^chunks: ' "$T/build-edit.log")"
mkdir -p "$T/empty"
run() { (cd "$T/empty" && "$B/program" --output "$T/empty/site") 2>&1; echo "rc=$?"; }
after=$(run)
expect "the build without a cache" made "$(build "$B" "$T/build-clean.log" --no-cache)"
clean=$(run)
case "$after" in *"$SAYS"*) ;; *) echo "$after"; fail "the build after an edit is the one before it" ;; esac
[ "$after" = "$clean" ] || { printf '%s\n---\n%s\n' "$after" "$clean"; fail "the build after an edit differs from a clean one"; }

# --- 5. std inside a project (76 s, 2026-12-28) -------------------------------
if [ -z "$SMALL" ]; then
  if (cd "$B" && "$BIN" check ./std --std-path ./std) > "$T/std.log" 2>&1; then
    echo "worktree_gate: std: $(grep 'file(s) passed' "$T/std.log")"
  else
    grep -m 5 '^error' "$T/std.log"
    fail "std, checked in a project: $(grep -c '^error' "$T/std.log") errors, $(tail -1 "$T/std.log")"
  fi
fi

[ $failed = 0 ] && echo "worktree_gate: PASS"
exit $failed
