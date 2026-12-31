#!/usr/bin/env bash
# ci-windows-llvm.sh [<version of LLVM> | zig | bundled]
#
# For the Windows jobs of backend-llvm.yml: put a clang on the PATH of the job's later steps. Without an argument it is
# the LLVM of the runner's image, or Chocolatey's; with a version, that release of the LLVM project; with `zig`, zig's
# wheel and the image's LLVM; with `bundled`, Yo's own toolchain and the image's LLVM. It says which Python that LLVM's lldb loads (the output `python`).
set -euo pipefail
asked=${1:-}
llvm="/c/Program Files/LLVM"
arch=x64
[ "$RUNNER_ARCH" = ARM64 ] && arch=arm64

again() { for _ in 1 2 3; do "$@" && return 0; sleep 60; done; return 1; }
choco_llvm() { choco install llvm -y --no-progress > choco.txt || { tail -15 choco.txt; return 1; }; }

case $asked in
  "" | zig | bundled) again choco_llvm ;;
  *)
    file=LLVM-$asked-$([ $arch = arm64 ] && echo woa64 || echo win64)
    ext=exe
    [ "${asked%%.*}" -ge 23 ] && ext=msi
    again curl -fsSL --retry 3 -o "$file.$ext" "https://github.com/llvm/llvm-project/releases/download/llvmorg-$asked/$file.$ext"
    llvm=/c/llvm-$asked
    mkdir -p "$llvm"
    # The installers are not run: 7-Zip unpacks the first kind, and `msiexec /a` the second.
    if [ $ext = exe ]; then 7z x -y "-o$(cygpath -w "$llvm")" "$file.exe" > /dev/null
    else MSYS2_ARG_CONV_EXCL='*' msiexec.exe /a "$file.msi" /qn "TARGETDIR=$(cygpath -w "$llvm")"; fi
    clang=$(find "$llvm" -name clang.exe | head -1)
    [ -n "$clang" ] || { echo "::error::no clang.exe in $file.$ext"; find "$llvm" -maxdepth 3 | head -20; exit 1; }
    llvm=$(dirname "$(dirname "$clang")")
    ;;
esac
cygpath -w "$llvm/bin" >> "$GITHUB_PATH"
export PATH="$llvm/bin:$PATH"
clang --version | head -3
# AddressSanitizer's DLL, for a program that `yo test` does not start.
cygpath -w "$(clang --print-resource-dir)/lib/windows" >> "$GITHUB_PATH"
if [ "$asked" = bundled ]; then ./yo-suite.exe toolchain install; ./yo-suite.exe toolchain path; fi
if [ "$asked" = zig ]; then
  zig=$PWD/zig-wheel/ziglang/zig.exe
  python -m pip install --quiet --target zig-wheel ziglang==0.16.0
  if [ $arch = arm64 ]; then
    # zig 0.16's own build for this chip crashed at `zig cc --version` in one job and stood still in another (2026-12-31).
    # How often is said here, and the tests take its x64 build, which Windows emulates and which compiles for arm64 too.
    bad=0
    for _ in 1 2 3 4 5 6 7 8 9 10; do timeout -k 5 60 "$zig" cc --version > /dev/null 2>&1 || bad=$((bad + 1)); done
    echo "zig's build for arm64: $bad of 10 starts failed"
    rm -rf zig-wheel
    python -m pip install --quiet --target zig-wheel --platform win_amd64 --only-binary=:all: --no-deps ziglang==0.16.0
  fi
  cygpath -w "$PWD/zig-wheel/ziglang" >> "$GITHUB_PATH"
  "$zig" cc --version | head -2
  # zig alone, before any test: a job in which it stands still says so within minutes.
  printf '#include <stdio.h>\nint main(void) { puts("through zig"); return 0; }\n' > zig-probe.c
  start=$SECONDS
  timeout -k 10 900 "$zig" cc -target $([ $arch = arm64 ] && echo aarch64 || echo x86_64)-windows-msvc zig-probe.c -o zig-probe.exe || { echo "::error::zig cc: rc=$? after $((SECONDS - start)) s"; exit 1; }
  echo "$(./zig-probe.exe), $((SECONDS - start)) s"
fi
if [ -f "$llvm/bin/liblldb.dll" ]; then
  python=$(llvm-readobj --coff-imports "$llvm/bin/liblldb.dll" | grep -io -m1 'python3[0-9]*' | tr -dc 0-9) || true
  minor=${python#3}
  echo "liblldb.dll loads python$python.dll"
  echo "python=3.${minor:-13}" >> "$GITHUB_OUTPUT"
fi
