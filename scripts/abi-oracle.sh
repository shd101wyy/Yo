#!/usr/bin/env bash
# The C ABI of the LLVM backend (src/codegen/llvm/abi*.yo) against clang, for
# every target it has rules for (plans/backlog/LLVM_BACKEND.md §3.4, gate OL2).
#
#   scripts/abi-oracle.sh <yo> [program.yo …]
#
#   1. Random prototypes (tests/llvm/abi-random.yo): one C file per target that
#      includes nothing, so one clang judges them all. clang lowers each
#      prototype and the signatures are compared (scripts/abi-compare.py).
#   2. Each program (default: the layout corpus), compiled with
#      YO_ABI_CHECK=dump: the prototypes of its functions, the same way for
#      every target; and the functions of its emitted C as clang defines them
#      for this machine, compared by name. The second says that what the
#      backend lowers is what the C backend declares.
#
# ABI_ORACLE_CLANGS names the clangs, with a `:` between two (default: clang).
# They run beside each other, ABI_ORACLE_JOBS at a time (default: every core).
# A nix-wrapped clang needs NIX_HARDENING_ENABLE= set to the empty string.
set -euo pipefail
yo=${1:?usage: abi-oracle.sh <yo> [program.yo …]}
shift
here=$(cd "$(dirname "$0")/.." && pwd)
[ $# -gt 0 ] || set -- "$here/tests/layout/corpus.yo"
IFS=: read -ra clangs <<< "${ABI_ORACLE_CLANGS:-clang}"
out=$(mktemp -d "${TMPDIR:-/tmp}/abi-oracle.XXXXXX")
trap 'rm -rf "$out"' EXIT
limit=${ABI_ORACLE_JOBS:-$(nproc 2>/dev/null || echo 4)}
fails=0

compare() { # <triple> <ours.ll> <clang.ll>
  case $1 in
    aarch64-*) python3 "$here/scripts/abi-compare.py" --arm64 "$2" "$3" ;;
    *) python3 "$here/scripts/abi-compare.py" "$2" "$3" ;;
  esac
}

# One clang on one C file, its verdict in <log>, beside the others.
judge() { # <log> <title> <triple> <ours.ll> <clang> <arguments of clang…>
  local log=$1 title=$2 triple=$3 ours=$4 clang=$5
  shift 5
  while [ "$(jobs -rp | wc -l)" -ge "$limit" ]; do sleep 0.1; done
  {
    echo "$title, $("$clang" -dumpversion)"
    if "$clang" -std=c11 -w -S -emit-llvm -o "$log.ll" "$@" && compare "$triple" "$ours" "$log.ll"; then touch "$log.ok"; fi
    rm -f "$log.ll"
  } > "$log" 2>&1 &
}

# Print the verdicts of a directory once all are in.
verdicts() { # <dir>
  local log
  wait
  for log in "$1"/*.log; do
    cat "$log"
    [ -e "$log.ok" ] || fails=$((fails + 1))
  done
}

# Give the units of a dump to each clang.
units() { # <dump> <name>
  local dir=$out/$2 triple llvm i
  mkdir "$dir"
  awk -v out="$dir" '
    /^\/\/ abi unit / { f = out "/" $4 ".c"; ll = out "/" $4 ".ll"; print $4 > (out "/targets"); next }
    /^\/\/ abi want/ { f = ll; next }
    /^\/\/ abi end/ { f = ""; print "  " substr($0, 13); next }
    /^\/\/ left out/ { print "  " substr($0, 4); next }
    f { print > f }
  ' "$1" | sort | uniq -c
  if [ ! -s "$dir/targets" ]; then
    echo "abi-oracle: $2 printed no unit" >&2
    exit 1
  fi
  while read -r triple; do
    # clang declares a function only when something uses it.
    { echo "void* used[] = {"; sed -n 's/^declare.* @\(F[0-9]*\)(.*/(void*)\1,/p' "$dir/$triple.ll"; echo "};"; } >> "$dir/$triple.c"
    # LLVM spells MinGW its own way (src/target.yo, clang_triple).
    case $triple in
      *-pc-windows-gnu | *-pc-windows-gnullvm) llvm=${triple%%-*}-w64-mingw32 ;;
      *) llvm=$triple ;;
    esac
    for i in "${!clangs[@]}"; do
      judge "$dir/$triple.$i.log" "$2, $triple" "$triple" "$dir/$triple.ll" "${clangs[$i]}" --target="$llvm" "$dir/$triple.c"
    done
  done < "$dir/targets"
  verdicts "$dir"
}

"$yo" compile "$here/tests/llvm/abi-random.yo" --std-path "$here/std" --cc clang -o "$out/random"
"$out/random" > "$out/random.txt"
units "$out/random.txt" prototypes

n=0
for program in "$@"; do
  n=$((n + 1))
  name=program$n
  echo "$name is $program"
  if ! YO_ABI_CHECK=dump "$yo" compile "$program" --std-path "$here/std" --cc clang --skip-c-compiler --backend c --emit-c-to "$out/$name.c" 2> "$out/$name.txt"; then
    grep -v '^typedef\|^declare\|^_Static_assert' "$out/$name.txt" | tail -40
    echo "abi-oracle: $program does not compile" >&2
    exit 1
  fi
  units "$out/$name.txt" "$name"
  # The functions of the emitted C, each used, so clang writes the static ones.
  host=$(sed -n 's/^\/\/ abi names //p' "$out/$name.txt")
  sed -n '/^\/\/ abi names /,/^\/\/ abi end/p' "$out/$name.txt" | grep '^declare' > "$out/$name.ll"
  { echo "void* __abi_used[] = {"; sed -n 's/^declare.* @\([A-Za-z_0-9]*\)(.*/(void*)\1,/p' "$out/$name.ll"; echo "};"; } >> "$out/$name.c"
  mkdir "$out/$name-c"
  for i in "${!clangs[@]}"; do
    judge "$out/$name-c/$i.log" "$name, the emitted C, $host" "$host" "$out/$name.ll" "${clangs[$i]}" \
      -fno-strict-aliasing -fwrapv -Xclang -disable-llvm-passes -I "$here/vendor/mimalloc/include" "$out/$name.c"
  done
  verdicts "$out/$name-c"
done
exit $((fails > 0))
