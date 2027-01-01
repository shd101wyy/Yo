#!/usr/bin/env bash
# Evaluate std's platform code for the targets this machine is not.
#
# `yo check` evaluates for the host, so a branch such as
# `(platform == Platform.Windows) => ...` of std is read by no local gate. A
# new rejection that std breaks there is first seen by a Windows runner
# (std/sys/pages.yo, #2789). This compiles, without a C compiler, one program
# per platform-dependent module of std and per target.
#
# Usage, from the repository root:
#   YO=<yo binary> [JOBS=n] bash scripts/check-std-targets.sh [module.yo ...]
# About 20 CPU minutes for the whole list; name modules to check only those.
set -uo pipefail
YO=${YO:-yo}
JOBS=${JOBS:-8}
TARGETS="x86_64-pc-windows-msvc aarch64-apple-darwin wasm32-wasip1"
# The modules that refuse a target on purpose: "<module> <target>".
REFUSED="std/heap/page.yo wasm32-wasip1"
[ -d std ] || { echo "run from the repository root" >&2; exit 2; }
command -v "$YO" > /dev/null || { echo "no yo binary: $YO" >&2; exit 2; }
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
if [ $# -gt 0 ]; then modules=("$@"); else
  mapfile -t modules < <(git grep -lE 'Platform\.(Windows|Macos)|_is_wasm|libc/(windows|macos)|platform ==' -- std | grep -v '\.test\.yo$')
fi
[ ${#modules[@]} -gt 0 ] || { echo "no module selected" >&2; exit 2; }
one() { # <module.yo> <target>
  local name log rc
  name=$(echo "${1%.yo}" | tr / -).$2
  log=$OUT/$name.log
  printf 'm :: import("%s");\nmain :: (fn() -> unit)(());\nexport(main);\n' "${1%.yo}" > "$OUT/$name.yo"
  "$YO" compile "$OUT/$name.yo" --std-path ./std --target "$2" --skip-c-compiler --backend c --emit-c-to "$OUT/$name.c" > "$log" 2>&1
  rc=$?
  rm -f "$OUT/$name.c"
  if [ "$1 $2" = "$REFUSED" ]; then
    [ $rc -ne 0 ] || echo "FAIL $1 $2: compiles, and it is listed as refused"
  elif [ $rc -ne 0 ]; then
    echo "FAIL $1 $2: $(grep -m1 -aE '^(yo: )?error' "$log")"
  fi
}
export -f one
export YO OUT REFUSED
for m in "${modules[@]}"; do for t in $TARGETS; do echo "$m $t"; done; done |
  xargs -P "$JOBS" -L1 bash -c 'one "$1" "$2"' _ > "$OUT/failures"
sort "$OUT/failures"
n=$(wc -l < "$OUT/failures")
echo "check-std-targets: ${#modules[@]} modules, $(echo "$TARGETS" | wc -w) targets, $n failed"
[ "$n" -eq 0 ]
