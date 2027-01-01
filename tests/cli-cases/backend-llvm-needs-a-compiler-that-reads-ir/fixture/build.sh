# build.sh <what is on PATH> <options>: ask for a build through LLVM on a machine whose C compilers are these, or, with
# `--by-default` first, for a build whose backend nobody names. The compilers say their version and no more. One that is
# asked anything else was taken: then its name is all that is printed.
gcc=$'gcc (GCC) 14.3.0\nCopyright (C) 2024 Free Software Foundation, Inc.'
case $1 in
  gcc) set -- "$@" -- gcc "$gcc" cc "${gcc/gcc (/cc (}" ;;
  old) set -- "$@" -- clang 'Ubuntu clang version 14.0.0-1ubuntu1.1' gcc "$gcc" ;;
  apple) set -- "$@" -- gcc 'Apple clang version 17.0.0 (clang-1700.0.13.5)' ;;
  apple-old) set -- "$@" -- clang 'Apple clang version 15.0.0 (clang-1500.3.9.4)' ;;
  none) set -- "$@" -- ;;
  old-and-zig) set -- "$@" -- clang 'clang version 16.0.6' zig 'clang version 21.1.0' ;;
  gcc-and-new) set -- "$@" -- gcc "$gcc" cc 'Debian clang version 19.1.7 (3+b1)' ;;
esac
shift
options=()
while [ "$1" != -- ]; do options+=("$1"); shift; done
shift
rm -rf bin taken && mkdir bin
while [ $# -gt 0 ]; do
  printf '#!/bin/sh\ncase "$*" in "-###"*) exit 1 ;; *--version*) cat <<X\n%s\nX\n;; *) echo %s > taken; exit 1 ;; esac\n' "$2" "$1" > bin/$1
  chmod +x bin/$1
  shift 2
done
for tool in cat sh; do ln -s "$(command -v $tool)" bin/$tool; done
command=(compile main.yo --backend llvm -o app)
if [ "${options[0]}" = --by-default ]; then command=(compile main.yo -o app); options=("${options[@]:1}"); fi
if [ "${options[0]}" = --as-a-build ]; then command=(build --backend llvm); options=(); fi
YO_STD="$REPO_ROOT/std" YO_OFFLINE=1 YO_TOOLCHAIN_DIR="$PWD/nowhere" PATH="$PWD/bin" "$YO_SELF_BIN" "${command[@]}" "${options[@]}" > log.txt 2>&1
# The id of the bundled toolchain changes with each release of it.
if [ -e taken ]; then echo "taken: $(cat taken)"; else sed -E "s/[0-9]+\.[0-9]+\.[0-9]+-[0-9]+/<TOOLCHAIN_ID>/g" log.txt; fi
