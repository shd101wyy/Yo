#!/bin/bash
# dev-build.sh <output binary>: build the compiler of the worktree you stand in, for development.
# Not the canonical build: that is `yo build` with the seed, which CI does.
#
#   bash scripts/dev-build.sh /tmp/yo-mine
#
#  - The builder is $YO_BUILDER, or the `yo` on PATH. The newest compiler is the fastest one: v0.2.95 needs 2.3 times
#    fewer instructions than v0.2.94 for this build (plans/backlog/COMPILE_TIME.md §7.1).
#  - What was built once is not built again, in any worktree of this machine: the binary is kept under a key made of the
#    content of src/, std/, vendor/, the manifest, the builder, the C compiler and this recipe. YO_DEV_NO_CACHE=1 builds
#    it again.
#  - The C is 512 units linked with ThinLTO where the builder knows --chunk-fallback (v0.2.97) and the C compiler has a linker
#    for it, else one file. On a machine with many cores that is about five times sooner, and the compiler runs 3.8% more
#    instructions than a release's (COMPILE_TIME.md §7.3). YO_DEV_ONE_FILE=1: one file, for a measurement of the compiler.
#  - It takes its own slot of the heavy lock when the machine has one (scripts/heavy-lock.sh); take none around it.
#    YO_DEV_PRIORITY=1 queues it as a release blocker.
# Every error `yo check` finds in the modules src/main.yo reaches comes out here too.
set -u
OUT=${1:?usage: dev-build.sh <output binary>}
HERE=$(cd "$(dirname "$0")" && pwd)
[ -f src/main.yo ] && [ -d std ] || { echo "dev-build: run it in the root of a Yo checkout"; exit 2; }
YOB=$(command -v "${YO_BUILDER:-yo}") || { echo "dev-build: no builder: set YO_BUILDER or put yo on PATH"; exit 2; }
ROOT=${HEAVY_ROOT:-$HOME/Workspace/Yo-wt}
CACHE=${YO_DEV_CACHE:-$([ -d "$ROOT" ] && echo "$ROOT/.build-cache" || echo "${XDG_CACHE_HOME:-$HOME/.cache}/yo-dev-build")}
mkdir -p "$CACHE"
export YO_MAIN_STACK_MB=${YO_MAIN_STACK_MB:-4096}
# The Nix shell's clang adds hardening flags that cost the built compiler about 10% of its instructions.
export NIX_HARDENING_ENABLE=
command -v clang > /dev/null || { echo "dev-build: no clang on PATH"; exit 2; }
FLAGS=(--optimize 2 --cc clang)
[ -z "${YO_DEV_ONE_FILE:-}" ] && "$YOB" compile --help 2> /dev/null | grep -q -- --chunk-fallback &&
  FLAGS+=(--emit-chunks 512 --chunk-by module --chunk-fallback)
sha() { if command -v sha256sum > /dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }
git -c protocol.file.allow=always submodule update --init -q
key=$({
  git ls-files -co --exclude-standard -- src std build.yo yo.toml yo.lock | while IFS= read -r f; do [ -f "$f" ] && printf '%s\0' "$f"; done | xargs -0 cksum
  git ls-files -co --exclude-standard -- src std build.yo yo.toml yo.lock | while IFS= read -r f; do [ -f "$f" ] && cat "$f"; done | sha
  git submodule status | awk '{ print $1, $2 }' | tr -d '+-'
  git submodule foreach -q 'git diff HEAD; git ls-files -o --exclude-standard | while IFS= read -r f; do cksum "$f"; done'
  sha < "$YOB"
  clang --version
  echo "${FLAGS[*]}"
} | sha | cut -c1-24)
# A second worktree with the same content waits for the first one's build.
if command -v flock > /dev/null; then exec 9> "$CACHE/$key.lock"; flock 9; fi
if [ -x "$CACHE/$key/yo" ] && [ -z "${YO_DEV_NO_CACHE:-}" ]; then
  cp "$CACHE/$key/yo" "$OUT" && echo "dev-build: from the cache, $key" && exit 0
fi
"$YOB" install > /dev/null || { echo "dev-build: yo install failed"; exit 1; }
if [ -d "$ROOT" ]; then
  # shellcheck source=scripts/heavy-lock.sh
  source "$HERE/heavy-lock.sh"
  trap heavy_drop EXIT
  heavy_take "dev-build $(basename "$PWD") $key" ${YO_DEV_PRIORITY:+priority}
fi
start=$(date +%s)
dir=$(mktemp -d "$CACHE/tmp.XXXXXX")
"$YOB" compile src/main.yo --std-path ./std "${FLAGS[@]}" -o "$dir/yo" > "$dir/log" 2>&1
rc=$?
if [ $rc != 0 ]; then
  grep -m8 -A6 -E '^error|error:' "$dir/log"
  echo "dev-build: FAILED rc=$rc, log $dir/log"
  exit $rc
fi
rm -rf "${CACHE:?}/$key"
mkdir -p "$CACHE/$key"
mv "$dir/yo" "$dir/log" "$CACHE/$key/"
rm -rf "$dir"
echo "$PWD $(git rev-parse HEAD) $(($(date +%s) - start))s" > "$CACHE/$key/from"
cp "$CACHE/$key/yo" "$OUT" && echo "dev-build: built in $(($(date +%s) - start))s, $key"
# What nobody asked for in two weeks goes.
find "$CACHE" -mindepth 1 -maxdepth 1 -mtime +14 ! -name cc -exec rm -rf {} +
