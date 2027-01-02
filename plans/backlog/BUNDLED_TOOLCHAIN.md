# The bundled toolchain: Yo compiles with no C compiler installed

**Status: DECIDED 2026-12-25; stages S0, S1 and S3 are done: on a Linux and on a Windows host the bundled toolchain is the default.** The archives of these
four hosts are published (release `toolchain-22.1.8-4`, 2027-01-02) and pinned in `yo`. G-T passed with them on Linux (run
52981205157 on 1d4a7e535a: 28 jobs, Debian and Alpine, x86_64 and aarch64) and on Windows (run 52998380797 on 970b522715: ten
jobs, x86_64 and arm64). macOS (S2) is the default in v0.2.100: its archives are published, and no `yo` pins them yet. The maintainer decided the goal and the shape; the
design adviser wrote this plan and the ruling
[`VERDICTS-138`](../verdicts/VERDICTS-138-the-bundled-toolchain.md), whose sizes are the estimates from before S0.
Registry rows: `BUNDLED_TOOLCHAIN.BT-D1` to `BT-D8`, and `LLVM_BACKEND.LB-D9` as amended. §12 lists what the
maintainer may want to overturn.

**Changed on 2027-01-01 ([`VERDICTS-140`](../verdicts/VERDICTS-140-wasm-without-emscripten-and-the-floor.md)): Emscripten is never fetched.** BT-D7 is superseded by
`VERDICTS-140.wasm-targets`, stage S4 keeps only its cross matrix, and §5.6 lists what the next build of the archives
carries for WebAssembly and for the targets with no operating system.

> **The maintainer, 2026-12-25:** "I dont want user to install separate C compiler." "Lets work the same way [as
> Zig]. Please note we need support all the platforms we currently supported." "Lets bundle our own clang and linker
> like zig did."

**Touches:** LLVM_BACKEND.LB-D9, LLVM_BACKEND.LB-D2, TARGET_TRIPLES.rust-triple

**M** marks a figure measured for this plan or for LLVM_BACKEND on 2026-12-25 (§11 has the commands), **R** a fact
read from the tree or from a named source, **E** an estimate. **S0** marks a figure measured by stage S0 (§11).
Licence statements are what the texts say, not legal advice.

## 1. The decisions

| Id | Decision |
| --- | --- |
| BT-D1 | **Yo brings its own C toolchain, and it is the default driver on every host**, whether or not a system compiler is installed. `--cc clang\|gcc\|zig\|emcc\|cc` names a system compiler, and then the system's own headers and libraries are used, as today. `--cc bundled` names the default. `yo` itself links no LLVM (LB-D2 stands) |
| BT-D2 | **One multicall executable, built by us from LLVM's source release**, with clang, lld and the archive tools over one copy of LLVM, for the targets X86, AArch64 and WebAssembly. A workflow on GitHub's free runners builds it for the six hosts. Its version is pinned in the compiler and is apart from Yo's: a Yo patch release does not change it |
| BT-D3 | **A separate download per host**, fetched by the installer, or by `yo` on first use against a pinned SHA-256. Offline: `yo toolchain install <file>`. A missing toolchain is an error that names the remedies, never a silent switch to a system compiler |
| BT-D4 | **The C library of every bundled target is in the download, already built**: musl; glibc as headers, start files and symbol stubs of one baseline version; mingw-w64 over UCRT; wasi-libc; compiler-rt's builtins for each. MSVC's libraries and Apple's SDK are never shipped: they come from the machine |
| BT-D5 | **Windows: two new triples, `x86_64-pc-windows-gnullvm` and `aarch64-pc-windows-gnullvm`, which the bundle serves in full, become the default target of a Windows host** at stage S3. The `-msvc` triples stay, on request, with the machine's Visual Studio libraries |
| BT-D6 | **Sanitizer runtimes ship for a host's own targets**: ASan, UBSan, TSan, MSan and LSan on Linux glibc; ASan, UBSan and TSan on macOS; ASan and UBSan on Windows x64. None on musl, Windows arm64 or wasm, where asking for one is an error that says so |
| BT-D7 | **Superseded on 2027-01-01 by `VERDICTS-140.wasm-targets`: Emscripten is not fetched.** `wasm32-wasip1` leaves it when the runtime is ported to wasi-libc (DIRECT_WASM_BACKEND W0); until `wasm32-unknown-emscripten` is deleted (E1) it is built by an `emcc` that the user installed. *As decided on 2026-12-25:* Emscripten is a second component, fetched on first use of a target that needs it, from Emscripten's own servers at a pinned hash |
| BT-D8 | **The runtime is not shipped precompiled; mimalloc is.** The runtime templates stay C that each program compiles. mimalloc's object for each target is in the download (§9) |

## 2. What exists today

- **Targets** (R: `SUPPORTED_TARGETS`, `src/target.yo`): Linux x86_64 and aarch64, each `-gnu` and `-musl`; macOS
  aarch64 and x86_64; Windows `x86_64-` and `aarch64-pc-windows-msvc`, and `x86_64-pc-windows-gnu`; FreeBSD x86_64
  and aarch64; `wasm32-wasip1`; `wasm32-unknown-emscripten`. Release bundles exist for six hosts (R:
  `release.yml`): Linux x86_64 and arm64 (static musl), macOS arm64 and x86_64, Windows x64 and arm64.
- **The driver** (R: `src/target.yo`, `src/cli.yo`): with no `--cc`, the first of `clang`, `cc`, `gcc`, `zig` found
  on `PATH`. The emitted C is C11 and needs the target's libc, `-lm -pthread` on POSIX and five Win32 import
  libraries on Windows. `std/crypto/tls` adds the system's OpenSSL through pkg-config, or Schannel on Windows.
- **The installer** (R: `scripts/install.sh`, `docs/en-US/INSTALL.md`) installs clang with the system's package
  manager on Linux, asks for `xcode-select --install` on macOS, and for Visual Studio or Zig on Windows.
- **Both wasm targets go through Emscripten.** `wasm32-wasip1` is `emcc -sSTANDALONE_WASM`. The emitted C does not
  compile against wasi-libc: `mkdtemp`, `mkstemp` and others are undeclared (M: `probe/log-wasm32-wasip1.txt`).
- **`--cc zig` with `--target` is broken** (fixed by S1): Yo hands Zig the Rust triple and Zig 0.16.0 refuses it (M;
  `issues/fixed/2026-12-25-cc-zig-with-a-target-hands-zig-a-triple-it-cannot-parse.md`). On a Windows host with no
  `--target`, `--cc zig` builds for Zig's default, `windows-gnu`, under the name of the `-msvc` triple.
- **The host's libc is not detected** (fixed by S1): `detect_linux_abi` returns `Gnu` on every Linux host (R: its own comment).
- **Sizes of Yo's own download** (M): 18.3 MB (Linux x86_64 musl) and 11.4 MB (macOS arm64), as `.tar.gz`.

## 3. The shape

**`yo` stays free of LLVM.** `yo.c` still builds with any C compiler, the seed chain does not change, and LB-D2's
interface (IR text to a clang process) is the one interface to LLVM. The toolchain is a second program that `yo`
runs, as it runs `clang` today.

**One multicall executable, `yo-cc`.** LLVM builds it with `LLVM_TOOL_LLVM_DRIVER_BUILD=ON`: clang, lld (its ELF,
COFF, MinGW, Mach-O and wasm drivers), `llvm-ar`, `llvm-objcopy` and `llvm-dlltool` in one file, chosen by the
first argument (`yo-cc clang …`, `yo-cc ld.lld …`). S0 built it, and it holds them together.

**It needs the linker's names beside it.** Every tool runs by its first argument, but clang starts its linker as a file
named `ld.lld` (`ld64.lld`, `wasm-ld`, `lld-link`), which it looks for in its own directory first. With `yo-cc` alone,
one command that compiles and links fails: "posix_spawn failed: No such file or directory" (S0). So the tree holds
those four names as symbolic links to `yo-cc`. On Windows they are hard links that `yo` makes when it unpacks the
archive (E: not tried); the other way is for `yo` to compile with `-c` and write the linker's line itself.

Why one file and not clang and lld side by side: each of LLVM's own release binaries carries its own copy of LLVM
(M: clang 246.0 MB and lld 145.0 MB stripped on Linux x86_64, both all-target builds). About a quarter of clang's
symbols belong to targets Yo does not have (M: 42.9 of 162.6 MB), and a third of lld's (M: 42.3 of 128.1).

**Static, and built for the host's oldest supported system.** Linux: a static musl executable, like Yo's own Linux
release, so it runs on glibc and musl hosts alike. LLVM's own Linux binaries need the host's glibc 2.34 and
libstdc++ (M). macOS: links only `libSystem`, signed ad hoc. Windows: the static CRT, no redistributable.

**Layout of the download:**

```text
yo-toolchain-<id>-<host triple>/
  bin/yo-cc[.exe]
  bin/ld.lld, ld64.lld, wasm-ld, lld-link   links to yo-cc: clang looks for a linker by file name
  bin/llvm-symbolizer                       a link to yo-cc: a sanitizer's runtime looks for it by file name
  lib/clang/<llvm major>/include/           clang's own headers (0.6 MB packed, M)
  lib/clang/<llvm major>/lib/<target>/      compiler-rt builtins of every target; sanitizer runtimes of the host's
  sysroot/<target>/include, lib             the C library of each bundled target (§5)
  runtime/<target>/mimalloc.o, mimalloc-lto.o   §9
  runtime/mimalloc/source.sha256            the source they are made from (§9)
  NOTICES/                                  every licence text (§5.8)
  manifest.tsv                              file, SHA-256, origin, licence
```

## 4. Source, version and build

**A build of our own, from LLVM's signed source release.** Repackaging LLVM's release binaries was the other
candidate. It loses on five counts:

- LLVM publishes no macOS x86_64 build after 20.1.7 (R: LLVM_BACKEND §3.9).
- Its Linux binaries are dynamic against glibc 2.34 and libstdc++ (M), so they do not run on Alpine or on an old
  distribution, where Yo's own binary does.
- They are all-target builds with two copies of LLVM: 46 to 104 MB packed per host for clang and lld alone (M).
- The Windows arm64 archive holds no sanitizer runtime (M).
- A multicall executable cannot be made from them.

**The pin.** The newest LLVM release line on which the LLVM backend's oracles have run when S0 starts. Today that is
22.1.8 (R: LLVM_BACKEND §3.9's table: the ABI oracle on 22, mixing, sanitizers and LTO on 21.1.8). The pin is one
file, `toolchain.lock`: the LLVM version, the SHA-256 of each source archive (LLVM, musl, glibc, the Linux headers,
mingw-w64, wasi-libc) and of each built host archive.

**A bump** is one PR that changes `toolchain.lock` and nothing else, at most once for an LLVM major, never for a Yo
patch release. Its gate is G-T on every host (§10) and the LLVM backend's oracles. Old toolchain releases are never
deleted: an older `yo` still fetches the one it pins.

**Who builds it.** A workflow `toolchain.yml`, run by hand and on a change of `toolchain.lock`, on GitHub's hosted
runners, which are free for a public repository (R: the repository is public). One job per host on the runners the
release already uses (R: `release.yml`): `ubuntu-latest`, the arm64 Ubuntu runner, `macos-latest`,
`macos-26-intel`, `windows-latest`, `windows-11-arm`. One more job builds the sysroots once, on Linux, with the
driver that was just built; they do not depend on the host. The result is published as the assets of a release tag
`toolchain-<id>` in this repository. That release is the cache: nothing is rebuilt until the pin changes.

**Measured (S0, Linux x86_64):** 70, 97 and 114 minutes to compile and link in three runs on `ubuntu-latest` (3,343
build steps). The longest whole job took 1 h 58 min, a third of the six-hour limit, so the job needs no split and no
cache between runs. Actions' cache would not serve in any case: the repository's battery already fills its 10 GB. The
build takes 4 GB of disk. S1's numbers for both Linux hosts are in §11; the other four hosts are not measured. No money
is spent at any step.

**How the Linux build is made** (`scripts/toolchain/build-yo-cc.sh`, in the Alpine image that `toolchain.lock` pins):
Alpine's clang and libstdc++, a static link, no LTO. Musl's malloc and its x86_64 `memcpy` are replaced by mimalloc and
`scripts/musl-fastmem.c`, as in Yo's own release: `yo-cc` compiles `yo.c` at `-O2` in 205 s with them and in 243 s
without, and in 268 s and 328 s on another runner (S0). Two builds of one
day gave the same executable, byte for byte (S0). The image and
the exact version of each Alpine package are pinned, and the content of every package of the build's container, those
that came as a dependency too (`apk-set` in `toolchain.lock`): when Alpine replaces one, the build fails and the pin is
moved on purpose.

**The next Linux build has nothing of Alpine in it** (decided 2026-12-31, for the next LLVM version). Our own published `yo-cc`
builds it, as it builds the Windows one, against the musl of §5.1 with our patches and LLVM's libc++, zlib and zstd from pinned
sources; Alpine gives tools alone. The reasons:

- Alpine takes a replaced package out of its index at once and deletes the file later. On 2026-12-31 `musl-dev` 1.2.6-r7, which
  this build pins, had left the index one day after its successor came, and no build from the pins worked; r6, replaced on
  2026-11-30, was deleted. A copy of our own would have to hold GCC's packages as well.
- GCC's libstdc++ and libgcc leave the executable. With them go the one GPL part of it (under GCC's exception) and the
  source of GCC, 100 MB, that has to be published beside every archive today.
- musl's security fixes reach `yo-cc` and the programs it builds at the same time, from one place.

**How the libraries are built** (one job on Linux x86_64, since they do not depend on the host). Alpine gives this job tools
alone, none of whose files are in the output, so their versions are not pinned: they are in the log. Before an archive is
published, its `manifest.tsv` is compared with that of the last one, and every file whose hash changed needs a reason:

- `scripts/toolchain/build-glibc.sh`, in a Debian 11 image with the packages of one day of Debian's archive: glibc with
  gcc, for both architectures, and the kernel's user headers. gcc makes the start files and `libc_nonshared.a` alone.
- `scripts/toolchain/build-sysroots.sh`, in the Alpine image with no other compiler in it: `yo-cc` builds musl, the
  stubs, compiler-rt's builtins and start objects, wasi-libc, mimalloc and the sanitizer runtimes.
- `scripts/toolchain/assemble.py` puts one host's tree together with its notices and manifest and packs it with no time
  and no owner in the archive.

## 5. The C library of each target

How Zig does each part is read from the tree of Zig 0.16.0 (R: `lib/zig/libc/`), and from its documented behaviour
where the mechanism is in its compiler's source. The common difference: **Zig ships sources and builds each library
on first use; Yo ships them built.** Zig's way needs a build recipe for every libc inside the compiler. Ours costs
about 10 MB more download (E) and puts the recipes in a CI job. Zig's source form of the same eight targets is 9.6 MB
packed (M).

### 5.1 Linux, musl

Zig ships musl's sources (2.8 MB) and builds `libc.a` on demand. We build musl with our clang for x86_64 and aarch64
and ship the headers, `crt1.o`, `crti.o`, `crtn.o`, `rcrt1.o`, `Scrt1.o` and `libc.a`, and the Linux kernel's user
headers beside them. Output is static. MIT. musl 1.2.6 has four known security faults with a fix and no release: the
fixes are in `scripts/toolchain/musl/`, as Alpine carries them (one of them in two parts), and leave with the next musl. **Open:** nothing
tells of the next fix. The nightly job could compare the patches with those in Alpine's recipe.

### 5.2 Linux, glibc

Zig ships glibc's headers, the sources of its start files (`glibc/csu`) and one file, `abilists` (249 KB, M), that
lists every exported symbol of every glibc version. For the version asked it compiles the start files and writes
shared objects that hold the symbols, with their versions, and no code. The program links against those stubs and
loads the machine's real glibc when it runs.

We do the same with **one baseline version, glibc 2.31**, built in CI: the headers, `crt1.o`, `Scrt1.o`, `crti.o`,
`crtn.o`, `libc_nonshared.a`, and stubs of `libc.so.6`, `libm.so.6`, `libpthread.so.0`, `libdl.so.2`, `librt.so.1`
and the loader. A program built this way runs on glibc 2.31 and newer.

- The stubs are made from the symbol tables of that build (`scripts/toolchain/glibc-stubs.py`): each name with its
  version, kind and size. Names that glibc keeps at one address, such as `environ` and `__environ`, stay at one address
  in the stub: a program that takes a copy of the one must take the other with it. `libutil` and `libresolv` have stubs
  too, since `-l` may name them.
- Why 2.31: the runtime needs a Linux kernel of 5.6 or newer (R: INSTALL.md), and the distributions older than
  Debian 11 and Ubuntu 20.04 do not have one. Measured: the emitted C links for `x86_64-linux-gnu.2.31` and
  `aarch64-linux-gnu.2.31` and the x86_64 program runs on this box's glibc 2.40 (M: `probe/zc-summary.txt`).
- A host whose glibc is older than the baseline gets an error that names the `-musl` target.
- No glibc code is in a stub. The headers are LGPL-2.1-or-later; the start files carry glibc's exception that
  allows linking them into any program; the kernel headers are GPL-2.0 with the syscall note.

### 5.3 Libraries of the machine, for a native build

`std/crypto/tls` needs OpenSSL, and a project names its own libraries (`-l`, `--extern`, pkg-config). They are the
machine's, not the toolchain's. When the target is the host's own, and only then, the machine's include and library
directories are searched after the sysroot's. A cross build sees only the sysroot and what `-I`, `-L` and
`--sysroot` name. The machine's libraries may need names that only its own, newer glibc has, so such a link does not
insist that every name a shared library needs is known (`--allow-shlib-undefined`).

`detect_linux_abi` must tell a musl host from a glibc host (the loader `/lib/ld-musl-*.so.1`), because the default
target of a Linux host is its own libc. S1 carries that fix.

### 5.4 Windows

Zig ships mingw-w64: its headers (67.6 MB, 5.4 packed, M), its CRT sources and 783 `.def` files in `lib-common`
alone (R), from which it builds the import libraries on demand. Its default Windows target is `windows-gnu`.

We ship mingw-w64 built: headers, the CRT over UCRT, the import libraries, and compiler-rt's builtins, for x86_64
and aarch64. That is the target Rust names `*-pc-windows-gnullvm`. A program built for it needs `ucrtbase.dll`
and the system DLLs, which Windows 10 and later have, and no redistributable.

- **Measured:** the C that Yo emits for Windows compiles and links against mingw-w64 for x86_64 and for aarch64
  (M: `probe/zc-summary.txt`; cross-built on Linux, not run), with a PDB beside each.
- **The `-msvc` triples** keep meaning MSVC's CRT and the Windows SDK. Neither may be shipped: the SDK's `.lib`
  files "may be distributed unmodified when built as part of your program", the headers are not on the list, and the
  toolset's `lib` directory is not on Visual Studio's (R: LLVM_BACKEND §3.9). With the bundle, `yo-cc` compiles and
  `lld-link` links for `-msvc` against the machine's Visual Studio, as clang does today. Without Visual Studio the
  error names the `-gnullvm` triple and the Build Tools.
- **The default target of a Windows host becomes `-gnullvm`** (BT-D5). The alternatives fail: keeping `-msvc` as the
  default leaves a clean Windows machine unable to build, which is the goal; choosing by whether Visual Studio is
  installed makes one program two different binaries on two machines, which LB-D9 forbids for the backend and BT-D1
  forbids for the driver. Zig's default is the same.
- **The command line decides, and nothing else does** (the coordinator, 2027-01-01). With no `--cc` or with `--cc bundled` a Windows host
  builds for `-gnullvm`. With a compiler of the system named (`--cc clang|gcc|zig|cc`) it builds for `-msvc`, whose headers and
  libraries that compiler takes from the machine: a system clang has no mingw-w64, so `-gnullvm` with it does not link. `--target` goes
  before both. `host_target` in `src/target.yo` is the one place (`host_windows_abi`).
- What changes for a program: it links `ucrtbase.dll` and not `vcruntime140.dll`; static libraries are
  `lib<name>.a`; a C library built by MSVC (vcpkg's `x64-windows`) is linked with `--target …-msvc`. `yo.exe`
  itself stays an `-msvc` build until its own gate.
- `x86_64-pc-windows-gnu` keeps meaning a system MinGW with gcc's runtime, through `--cc gcc`.

### 5.5 macOS

**The maintainer, 2026-12-30: the toolchain ships without `libSystem.tbd` and without the darwin headers; "lets make sure
it's legal".** Apple's SDK agreement forbids redistributing the SDK (R: LLVM_BACKEND §3.9, section 2.7), and nothing that
Yo publishes may rest on a reading of it. Zig ships both files; Yo does not.

- **What a Mac gets**: `yo-cc`, clang's own headers, compiler-rt's builtins and sanitizers, mimalloc's object, and the
  libraries of the four Linux targets and of wasm. A program for Linux is built with nothing of Apple's installed.
- **A macOS program takes the SDK of the machine**, of either architecture: `SDKROOT`, else the directory that
  `DEVELOPER_DIR` or `xcode-select` names, else Xcode, else the Command Line Tools (`macos_sdk`, `src/toolchain.yo`).
  `xcrun` is not asked: on a Mac without either it opens a window. Without an SDK the error names
  `xcode-select --install`, before anything is downloaded.
- `yo` passes it as `-isysroot`, not as `--sysroot`: clang takes the oldest macOS that a program runs on from the SDK's
  version, and reads that from this option alone (R: `Darwin.cpp`, LLVM 22.1.8).
- An update of the SDK changes the key of Yo's object caches (`_cc_identity`): the bundled clang stays the same.
- `/usr/local/include` and `/usr/local/lib` are searched for a program of the machine, when they are there. Homebrew on an Intel
  Mac puts its files in them, and Apple's clang finds them because `xcrun`, which starts it, adds both (M, 2027-01-01: `clang -v`).
- **The SDK stays on Apple's machines.** Every step that reads it runs on a Mac or on a macOS runner; what leaves is what
  was compiled there.
- **A check holds it**: `assemble.py` refuses an archive with a `.tbd` file, a path of an Apple SDK, a sysroot of a macOS
  target, a header under Apple's licence, or a file whose origin and licence are not written down
  (`scripts/toolchain/assemble-test.sh`).
- The linker is lld's Mach-O port, inside `yo-cc`.
- **`yo-cc` itself** is made of LLVM's sources with its libc++ and builtins, zlib and zstd, all pinned; the build stops
  when the linker's map names another library. It loads `libSystem` and CoreFoundation (for `dsymutil`), which every
  macOS has.
- Our own macOS executables are signed ad hoc. Notarization needs a paid account, so there is none: a download by
  the install script runs, a download by a browser is stopped by Gatekeeper, as `yo` itself is today. An archive that a
  browser fetched is fine for `yo toolchain install <file>`: the files that `yo` writes do not carry the browser's mark.

### 5.6 WebAssembly

- **`wasm32-wasip1`:** wasi-libc's sysroot (0.2 MB of sources in Zig's tree, M) and the wasm32 builtins are in the
  download from S1, so the toolchain is there when W0 ports the runtime. Until W0 the target is built by Emscripten,
  as today.
- **`wasm32-unknown-emscripten`:** Emscripten is a compiler distribution of its own: a Python driver, its own LLVM,
  Binaryen, system libraries it compiles on first use, and the JavaScript glue. Zig makes none of it. Its packages
  are 264 to 348 MB for Linux and macOS and 626 to 709 MB for Windows x64, and there is none for Windows arm64 (M:
  `em-tags.json`, releases 4.0.12 and 7.0.5), before Node and Python.
- **It is not fetched** ([`VERDICTS-140`](../verdicts/VERDICTS-140-wasm-without-emscripten-and-the-floor.md), which supersedes BT-D7). The target is the one that the bundle does not
  serve: it is built by an `emcc` on `PATH`, as an `-msvc` triple is linked against the machine's Visual Studio
  libraries, and a missing `emcc` is an error that names emsdk. The target is deleted when markdown-yo and tetris-yo
  build without it (DIRECT_WASM_BACKEND §9, E1). Nothing of the fetch was built.
- **`wasm32-unknown-unknown`** (FREESTANDING) has no C library. It needs compiler-rt's builtins: a checked 64-bit
  multiply calls `__multi3` (M, 2027-01-01). Until the next build the driver names the wasip1 archive by its path,
  which links (M).

**What the next build of the archives carries.** No wasm phase needs a new build: wasi-libc of wasi-sdk-34, the
wasm32 builtins and `wasm-ld` are in all six archives (M, 2027-01-01). A change of an archive is a new toolchain id
for six hosts, so the next build, whenever it is made for its own reasons, carries all of this:

| Item | Why |
| --- | --- |
| `lib/clang/<v>/lib/wasm32-unknown-unknown/libclang_rt.builtins.a` | its own directory, so the driver names no other target's file |
| compiler-rt's builtins for `aarch64-unknown-none` and `x86_64-unknown-none` | 128-bit helpers are missing (M: `__udivti3`); the Linux archives hold Linux-only parts and are not safe to borrow |
| LLVM's **ARM** and **RISC-V** targets in `yo-cc` | `yo-cc` has X86, AArch64 and WebAssembly only (M: `--print-targets`). Without them no microcontroller triple can be served, and adding them later is another id for six hosts. About 3 MB packed for each host (E); the build job measures it first, and above 5 MB they are left out until a user asks |
| compiler-rt's builtins for `thumbv7em-none-eabihf` and `riscv32imac-unknown-none-elf` | soft `f64`, 64-bit division |
| nothing else | no libc for a bare target; no `wasm32-wasip1-threads` sysroot; no C++ library; no mimalloc for wasm; no Binaryen; no wasm engine |

**Tried on 2026-12-31** with the published Linux x86_64 archive of 22.1.8-3 and Wasmtime 51. The gate G-T builds nothing for wasm;
`prove-yo-cc.sh` runs one WASI program and links one freestanding module. `$T` is `yo toolchain path`, and `$CC` stands for

```bash
$T/bin/yo-cc clang --target=wasm32-wasip1 --sysroot=$T/sysroot/wasm32-wasip1
```

| What | How | Result |
| --- | --- | --- |
| Files, `clock_gettime`, a heap of 5 MB, `sqrt`, `unsigned __int128` | `$CC -O2 a.c`, and with `-flto=thin`; `wasmtime run --dir=.` | right |
| Debug information | `$CC -g a.c` | links |
| `printf("%Lf")` | `$CC ld.c -lc-printscan-long-double` | right; without the library the program stops when it prints one |
| `setjmp`, `longjmp` | `$CC -mllvm -wasm-enable-sjlj -mllvm -wasm-use-legacy-eh=false sj.c -lsetjmp`; `wasmtime run -W exceptions=y` | right; without `-wasm-use-legacy-eh=false` Wasmtime refuses the module |
| 128-bit `*` and `/` with no libc | `$T/bin/yo-cc clang --target=wasm32-unknown-unknown -O2 -ffreestanding -nostdlib -Wl,--no-entry fr.c` | **`__multi3` and `__udivti3` are undefined**: there are no builtins for this target. It links with those of wasip1 (`lib/clang/22/lib/wasm32-unknown-wasip1/libclang_rt.builtins.a`, 108 KB) named in the command |
| Threads | `$CC -pthread -matomics -mbulk-memory a.c` | **does not link**: wasi-libc is built without atomics, and there is no `wasm32-wasip1-threads` sysroot |

There is no C++ library for wasm and no object of mimalloc. The C that Yo emits for `hello.yo` with `--target wasm32-wasip1` does not
compile against wasi-libc: 14 errors, all in the POSIX part of the runtime (`termios.h`, `sigaction` and its flags, `kill`, `mkstemp`,
`mkdtemp`). `termios.h` is a fatal one, so there may be more behind it. That is W0's port. Not tried: a browser, and the archives
of the five other hosts, which hold the same files for wasm.

### 5.7 FreeBSD

`x86_64-` and `aarch64-unknown-freebsd` are in `SUPPORTED_TARGETS` and have no release bundle. The download has no
FreeBSD library. `yo-cc` targets FreeBSD with a `--sysroot` the user gives, as clang does today. A stub set like
glibc's is a later addition with its own row.

### 5.8 Licences and notices

| Piece | Licence | In the download |
| --- | --- | --- |
| LLVM, clang, lld, compiler-rt | Apache-2.0 with the LLVM exception | the executable, clang's headers, the runtimes |
| zlib, zstd, if linked into `yo-cc` | zlib, BSD-3-Clause | inside the executable |
| musl | MIT | headers, start files, `libc.a` |
| glibc | LGPL-2.1-or-later; start files with the linking exception | headers, start files, `libc_nonshared.a`; stubs hold no code |
| Linux user headers | GPL-2.0 with the syscall note | headers |
| mingw-w64 | ZPL-2.1, with public-domain and BSD parts; 91 headers from Wine are LGPL-2.1-or-later, and so is a part of `bthdef.h`; no compiled file is (M, v14.0.0). `stdarg.h`, `dxcapi.h` and the objects for gprof are left out ([`mingw-w64-licences`](../../scripts/toolchain/mingw-w64-licences)) | headers, CRT, import libraries |
| Apple's SDK, and Zig's darwin set made from it | Apple's agreement forbids giving it away | **nothing** (maintainer, 2026-12-30) |
| libc++, libc++abi | Apache-2.0 with the LLVM exception | inside the macOS executable |
| Code of others inside LLVM and libc++: xxHash, BLAKE3, Henry Spencer's regex, Unicode's tables, MD5, Ryu; with GCC's C++ library HP's and SGI's STL | BSD-2-Clause, CC0 or Apache-2.0, BSD-3-Clause, ISC, Unicode, public domain, Boost | inside the executable; the texts are `NOTICES/llvm-third-party.txt` in the macOS archives and `llvm-third-party-licences.txt` in the Linux ones, beside GPL-3.0's text |
| wasi-libc | Apache-2.0 with the LLVM exception, MIT, BSD | sysroot |
| mimalloc | MIT | objects |
| Emscripten | MIT and NCSA | not in the download and not fetched: the user's own, until the target is deleted |

`NOTICES/` holds each text, and `manifest.tsv` names the origin and licence of every file. A program that links musl
or mingw-w64's CRT statically carries their code; the manual says so.

## 6. Sanitizers

compiler-rt's runtimes are built by the same workflow and shipped for the host's own targets only.

| Host and target | ASan | UBSan | TSan | MSan | LSan |
| --- | --- | --- | --- | --- | --- |
| Linux x86_64 and arm64, `-gnu` | yes | yes | yes | yes | yes |
| Linux, `-musl` | no | minimal runtime | no | no | no |
| macOS arm64 and x86_64 | yes | yes | yes | no: LLVM has none | with ASan |
| Windows x64, `-gnullvm` | yes | yes | no | no | no |
| Windows arm64 | no: LLVM has none (M) | minimal runtime | no | no | no |
| a cross target, the wasm targets | no | no | no | no | no |

- A `--sanitize` the row does not have is an error that names the row, never a build without the flag.
- `yo test` asks for ASan by default. On a musl host or target it runs without, and says so once.
- Cost: 0.6 to 4.8 MB packed per host (M, from LLVM's own archives).
- A runtime walks the stack with `_Unwind_Backtrace`, which gcc's toolchain takes from `libgcc_s`. LLVM's libunwind is
  inside our runtimes, so a program needs nothing more.
- `zig cc` links TSan and neither ASan nor MSan (M: LLVM_BACKEND §3.9). That stays true of `--cc zig`.

## 7. Size, download and updates

| | Packed, MB | How known |
| --- | --- | --- |
| Yo's own download | 11 to 18 | M |
| clang and lld from LLVM's archives, all targets, two copies of LLVM | 46 to 104 | M |
| `yo-cc`, three targets, one copy, Linux x86_64 | 26.3 (106.3 raw) | S0, `xz -9`; 40.3 with gzip |
| the same with clang's headers and compiler-rt's x86_64 builtins | 27.0 | S0, `tar.xz`; 41.7 as `.tar.gz`, 29.5 as `.tar.zst` |
| The sysroots of all bundled targets, built | 15 to 25 | E; 9.6 as sources (M) |
| Sanitizer runtimes | 0.6 to 4.8 | M |
| `llvm-symbolizer` and `dsymutil` inside `yo-cc` | 1.0 raw | S0. The symbolizer is in from S1: without it a sanitizer's stack trace has no function names or lines. `dsymutil` is S2's |
| **One Linux host's toolchain** | **32.4 (x86_64), 29.7 (arm64)** | S1, `.tar.xz`, 187 and 181 MB unpacked, 6,047 files, with five targets and mimalloc's objects. The estimate was 43 to 57 |
| **the same with mingw-w64 for Windows x86_64 and arm64** | **44.7 (x86_64), 42.0 (arm64)** | id 22.1.8-3, 351 and 346 MB unpacked, 9,154 files |
| Zig's download, for scale | 53 to 60, Windows 96 to 100 | M |

- **The archive is `.tar.xz`.** gzip, which Yo's own archives use, makes it half as large again (S0). `yo` decodes it
  itself (`src/xz.yo`), because a small machine has `tar` and no `xz` (`debian:stable-slim` is one).
- **Not inside Yo's download.** The toolchain is three to four times Yo's size and changes about twice a year; Yo
  changes every few days. `install.sh` and `install.ps1` fetch both. `--no-toolchain` skips it.
- **Where it lives.** `<prefix>/lib/yo/toolchains/<id>/`, beside the releases in `<prefix>/lib/yo/<tag>/`, so every
  installed version of `yo` that pins `<id>` shares it. `yo` looks in `$YO_TOOLCHAIN_DIR`, then there, then in
  `<cache>/toolchains/<id>/`.
- **On first use**, when it is in none of those places, `yo` fetches it into the cache: one line with the size, the
  SHA-256 checked against the pin, an atomic rename as the package store does.
- **Offline** (`--offline`, `YO_OFFLINE=1`): no fetch. The error names the asset, its hash and
  `yo toolchain install <file>`, which checks the hash and unpacks. `yo toolchain path` prints the directory.
- **`yo version install`** installs a version's toolchain with it when the cache does not hold that pin.
  `yo cache gc` keeps every toolchain that an installed version pins.
- **Which compiler wins.** The bundled one, always, when no `--cc` is given: the same program is built by the same
  compiler on every machine. A system clang is used only when `--cc clang` asks. While a host has no bundle yet (the
  stages of §10), that host keeps today's search.
- **Zig.** `--cc zig` stays a user's choice. Zig intends to move clang out of its main executable; when it does,
  `--cc zig` follows what Zig then ships, and nothing in the default path depends on it.

## 8. The LLVM backend

- **LB-D2 stands**: `yo` writes IR text and a clang process reads it. By default that process is now one pinned
  clang. The table of spellings that differ by clang version is exercised only by `--cc clang`, whose floor stays 18.
- **LB-D9 is amended**: the default driver, like the default backend, is the same on every machine; "no toolchain is
  bundled before v0.3.0" is deleted. The error for a compiler that cannot read IR names `--cc bundled` first.
- **The C unit** that every LLVM build keeps (LB-D6: the runtime templates, mimalloc, the `main` wrapper, the
  getters of `c_include` names) is compiled by the same `yo-cc` in the same invocation. One invocation that mixes C,
  `.ll` and `.bc` is measured on clang 21 (R: `measurements.md` section 4).
- **The flags for IR text.** clang 22 reads the backend's plain subset, with no triple and no data layout line, and warns
  "overriding the module target triple" once for each `.ll` file (S0); `yo` passes `-Wno-override-module`.
- **LTO** is ThinLTO through lld on every host, where today its spelling depends on the compiler found.
- **A bitcode serializer** (LB-D2's fallback) becomes safe on the default path, because the reader's version is known.
- **The flip and the bundle do not share a release on one platform.** G-L counts batteries of one compiler; changing
  the default driver restarts its count there. So on each platform the bundle becomes the default either before
  G-L starts counting or after the flip. Neither waits for the other: if S1 is not the default on Linux when G-L
  starts, the flip goes ahead on the system's clang and the bundle follows v0.2.100.
- LLVM_BACKEND §3.9's paragraph "No bundle before v0.3.0" is replaced by a pointer to this plan.

## 9. A precompiled runtime

The question: ship the runtime templates and mimalloc compiled for each target, as Rust ships its std, so that a
program compiles less C.

**Measured** (seed v0.2.93, Linux x86_64, clang 21.1.7, one run each on a loaded box; `probe/rt-summary.txt`), for a
program of 13 lines:

| Step | Time |
| --- | --- |
| Yo's front end, to C | 21.0 s |
| clang, all the emitted C of the program, runtime templates included (4,308 lines), `-O0` | 2.3 s |
| the same, `-O2` | 3.7 s |
| clang, mimalloc's `static.c`, `-O0` | 2.2 s |
| the same, `-O2` | **15.5 s** |

So the runtime templates are not where the time is, and mimalloc at `-O2` was. Since v0.2.95 it is compiled once for
each C compiler and set of flags: `_mimalloc_object` (`src/cli.yo`) keeps its object in `<cache>/objects/`, keyed by the
compiler and its version, the flags and the preprocessed source, and a later build links it.
The 15.5 s are the loaded box's: the same compile takes 1.9 s on a free GitHub runner (S0, clang 22.1.8).

**The ruling (BT-D8).**

- **mimalloc: yes.** It is one C library with no option that a program sets. The download holds its object for each
  target, built at `-O2` by the pinned `yo-cc`, with a bitcode twin for an LTO build. Yo's copy of mimalloc changes more
  often than the toolchain does, so `yo` takes the object only when its own copy has the hash that is beside it. The object cache gives the same
  gain to every build but the first of each compiler and flag set; what the shipped object still saves is that first
  compile. A sanitizer, `--cflags` or a sysroot gives another object, which the cache compiles from the source.
- **The runtime templates: no.** They cost two to four seconds inside the program's own C. Precompiled, each
  per-program choice becomes a variant or a boundary:
  - *Sanitizers.* MSan needs every object instrumented, TSan needs the runtime's own locks instrumented, and ASan
    sees less without it. A sanitizer build would compile the runtime from source anyway, so both paths would have to
    be kept the same for ever.
  - *The allocator.* `global_allocator` chooses the heap for one program, and the templates reach it through the
    program's own C. A precompiled runtime would call it through symbols, which puts a call boundary on allocation,
    the hottest path, unless every build is an LTO build.
  - *LTO.* Objects do not inline into the program. Bitcode does, and then the link compiles it again.
  - *Chunk 0.* The shared header and chunk 0 hold what the IR functions call (LB-D3). A library would replace that
    layout while the LLVM backend is being built on it.
- **When to ask again:** after the LLVM backend is the default on a platform and the bundle is too, and only if a
  measurement shows the C unit to be more than half of an ordinary build. The cost to attack first is the front end.

## 10. Stages, releases and the gate

A stage's release is a target, as every row of the roadmap is. No stage holds a release, the LLVM flip or v0.3.0;
what is not ready at v0.3.0 lands in the first 0.3.x release that has it.

| Stage | What | Size (*judgment*) | Target |
| --- | --- | --- | --- |
| S0, **done** | `toolchain.yml` builds `yo-cc` for Linux x86_64 from the pinned source. It records the build time, the size raw and packed, and what the executable needs from its host. No change to `yo` | done 2026-12-25 | v0.2.95 |
| S1, **done 2026-12-31** | **Linux hosts.** The sysroots of §5.1, §5.2 and §5.6, mimalloc's objects, `--cc bundled`, `yo toolchain`, the installer, the musl-host detection, the fix of `--cc zig` with a target. Opt-in first; the default on Linux when G-T is green there on one commit | one lane-week | v0.2.96 |
| S2 | **macOS hosts**, both architectures: the SDK of the machine (§5.5), signing, the gate | 4 to 6 days | v0.2.100 |
| S3, **done 2026-12-31** | **Windows hosts**, both architectures: mingw-w64, the two `-gnullvm` triples, the default target of a Windows host, `-msvc` through `lld-link`, the test suite on `-gnullvm` | one to one and a half lane-weeks | v0.2.99 |
| S4 | The cross matrix (every host builds for every bundled target), with the wasm part of G-T below. The Emscripten fetch is dropped (VERDICTS-140) | 2 to 3 days | v0.2.100 |

**Intel Macs** (the maintainer, 2026-12-31): Yo supports them until GitHub drops its Intel runners. Their archive is one row, so
it can be left out alone (the coordinator, same day):

- It ships when one complete run of G-T on `macos-26-intel` is green. Nothing holds a release for it.
- When that run is red for a reason of Intel's own that about a day of work does not repair, the arm64 archive ships alone. The
  switch is the line `host x86_64-apple-darwin` of `toolchain.lock` with its copy in `toolchain_pins` (`src/toolchain.yo`; a test
  compares them). Without it an Intel Mac compiles with Apple's clang as before, and `--cc bundled` ends with an error that says
  that no toolchain is published for that host.

Linux is first because its libraries are the simplest, its gate is a container, and it is where the installer runs a
package manager with `sudo` today.

### 10.1 Open points of S3 (Windows)

**Tried on 2026-12-30, on Linux, with the published `yo-cc`** (mingw-w64 14.0.0, SHA-256
`6eaf921d9eb987d3820b364ea9775bc19b965ec81490b6fdd716526c28e1995c`): it builds the headers and the CRT over UCRT for
both architectures with no other compiler, 9 minutes each with two jobs; compiler-rt's builtins too. The C that Yo emits
for `hello.yo` links for x86_64 and arm64, and `hello-mimalloc.yo` for x86_64. The programs load `KERNEL32.dll` and UCRT's
`api-ms-win-crt-*` names alone. ThinLTO with lld's cache and a PDB (`-gcodeview -Wl,--pdb=`) work for x86_64. **None of
these programs was run.** The headers of the two architectures are the same files; with one copy of them, both
architectures' libraries are 9.5 MB packed, and 16.7 MB with two.

| | Question | Recommendation |
| --- | --- | --- |
| W1 | Who builds `yo-cc.exe`: Visual Studio's compiler on a Windows runner, or a cross build on Linux by our own `yo-cc` against mingw-w64 and LLVM's libc++ | The cross build. One Linux runner makes both hosts, every input is pinned, and nothing of Microsoft's is linked in. It is the way llvm-mingw takes. **Done** (§11, stage S3): both executables are built, and they run |
| W2 | When the default target of a Windows host changes (BT-D5) | In the PR that changes the default compiler there, and not before: a system clang has no mingw-w64, so `-gnullvm` with it cannot link. Until then `--cc bundled` needs `--target <arch>-pc-windows-gnullvm`, and without one the error names it |
| W3 | Links: the archive holds `ld.lld` and four others as symbolic links, which Windows makes for an administrator or in developer mode only | The Windows archive holds `yo-cc.exe` alone, and `yo` makes hard links after unpacking (NTFS). A disk without them gets copies of 100 MB each, so there `yo` stops with an error |
| W4 | Header names that differ in case alone: 32 pairs, all in Linux's netfilter headers | Left out of both names, as in the macOS archive (`assemble.py` does it) |
| W5 | Where clang looks: `<sysroot>/<arch>-w64-mingw32/{include,lib}`, then `<sysroot>/include`, and `lib/clang/<major>/lib/<arch>-w64-windows-gnu/` for the builtins | Settled: one sysroot `sysroot/windows-gnullvm/` for both, with one `include/` at its top, which clang takes (tried), and `<arch>-w64-mingw32/lib` |
| W6 | Debug information: DWARF, as MinGW has it, or CodeView in a PDB, which Visual Studio's and Windows' debuggers read | CodeView and a PDB, what a build for `-msvc` gives today |
| W7 | ASan and UBSan for x64 (BT-D6): the runtime is C++ and needs a C++ library and libunwind for mingw-w64 | From W1's libc++, linked into the runtime's DLL. `yo test` finds a DLL by `PATH`, as it does for LLVM's own clang |
| W8 | Program and library names: `lib<name>.a`, `-l` and `--extern` for a target where `.lib` was usual | `.a` for `-gnullvm`; lld reads a `.lib` that is named in full |
| W9 | The clean machine of G-T: the runner has Visual Studio, LLVM, MinGW, Strawberry Perl's gcc and Git's own tools | Rename Visual Studio, the Windows Kits and `C:\Program Files\LLVM`, and set `PATH` to `System32` and Git alone |
| W10 | `x86_64-pc-windows-gnu` with `--cc bundled` | An error that names `-gnullvm`: the first means gcc's runtime |

Order: the two triples in `src/target.yo` and the tests on them first (a cross build from Linux and an artifact that a
Windows runner runs), then W1, then the driver on a Windows host, then G-T.

**The gate G-T, per host.** A machine with no `cc`, `gcc`, `clang`, `ld`, `as` and no C headers; the job fails if
any is found.

| Host | The clean machine |
| --- | --- |
| Linux x86_64 and arm64 | `debian:stable-slim` and `alpine` containers on the hosted runners |
| macOS arm64 and x86_64 | the hosted runner with every `Xcode*.app` and `/Library/Developer/CommandLineTools` moved away; `xcrun --show-sdk-path` must fail |
| Windows x64 and arm64 | the hosted runner with the Visual Studio and Windows Kits directories renamed, or a Server Core container; `where cl clang link` must fail |

On it, in this order:

1. Install Yo with the install script. Then again with the two archives copied in and the network off.
2. `yo compile` a program and run it; `yo init`, `yo build`, run.
3. The language test suite and `yo test ./std`, with the host's default sanitizer. The TLS tests run where the
   machine has OpenSSL's files, which the Linux containers install; elsewhere they are listed as skipped.
4. Each sanitizer of the host's row in §6, on a program that has the fault it finds.
5. A build for every other bundled target, and a run of those the leg can run (`wasmtime`, an emulator, or the
   artifact handed to that target's leg).
6. `yo.c` built by the bundled toolchain, and that `yo` checks `./src`.
7. The sizes and times, written to the job's summary.

**The wasm part of step 5** (VERDICTS-140 §D.4), with no `emcc` and no system clang on the machine:

1. A C program with a file, a clock, the heap and `sqrt` for `wasm32-wasip1`, run under wasmtime.
2. From W0: `yo compile` of a hello and of an async program for `wasm32-wasip1`, run under wasmtime.
3. From W4a: a `build.shared_library` module loaded by the shipped loader under node, a string in and out.
4. From W4b: a `wasm32-unknown-unknown` module with a checked 64-bit multiply, loaded under node, with the assertion
   that it has no imports. It proves that the builtins link.
5. From the wasm flip to LLVM: IR text and C mixed in one wasm link, with ThinLTO.

G-T runs on every `toolchain.lock` change and on every release. A host's default flips when one
complete run of G-T is green there on the commit that flips it; no count of days or batteries (maintainer, 2026-12-30).

**What runs today (S1).** `scripts/toolchain/gate.sh`, started by hand through `toolchain.yml` with `gate=true`, on both
architectures, in `debian:stable-slim` and Alpine, in six parts: `smoke` (steps 1, 2, 4 and 5), `self` (step 6, with the
C of `src/main.yo` that `yo` emits there; `prove-yo-cc.sh` builds the released `yo.c`) and the test suites in four
(step 3). Step 1 is the half with copied archives; `YO_TAG=<tag>` runs the half with the install script, from the first
release on that pins the archives. A program for the other architecture is linked and not run. Before the default changes, the workflow
that runs on every develop push must run it.

## 11. Measurements, and how to repeat them

Files are in `~/Workspace/Yo-wt/coord-logs/v94/bundled-toolchain/`, outside the tree. Machine: Linux x86_64, glibc
2.40; Zig 0.16.0 (clang 21.1.8 inside); clang 21.1.7; the released Yo v0.2.93.

- **Sizes in Zig's tree**, per target: `zig-0.16.0-libc-sizes.txt` (`du`, and `tar | xz -9`).
- **The emitted C on each target:** `probe/hello.yo`; `yo compile … -t <triple>` wrote the C for seven triples;
  `probe/zc.sh` compiled and linked each with `zig cc`, which stands in for a clang, an lld and the target's
  library with no system toolchain. Results in `probe/zc-summary.txt`: the four Linux targets and the two Windows
  ones link; the x86_64 Linux programs run here.
- **macOS:** the same with `-target aarch64-macos` and one empty `sys/syscall.h`; the arm64 program was copied to a
  Mac (macOS 26.6.2) and run; `otool -L` and `codesign -dv` there. The x86_64 one links and was not run (no Rosetta).
- **Emscripten's packages:** `em-tags.json` from the emsdk repository, then a `HEAD` request for each file.
- **Where a build's time goes:** `probe/rt.sh`.
- **The bundle of LLVM's own binaries, the licence texts, Zig's and Rust's downloads:** measured for LLVM_BACKEND
  (`~/Workspace/Yo-wt/coord-logs/v94/llvm/measurements.md`, section 2), not repeated.

**Stage S0** (LLVM 22.1.8; runs 51737923773, 51756214344 and 51775804791 of the workflow):

- `scripts/toolchain/prove-yo-cc.sh` runs `yo-cc` in containers with no C compiler, no linker, no C headers and no
  network: `debian:stable-slim`, Alpine, and an image with no file at all. One sysroot, Alpine's musl 1.2.6 package.
- In the first two it compiles and links C with a `.ll` file, in one command and in two, with ThinLTO and as
  static-pie; uses `llvm-ar`, `llvm-objcopy` and `llvm-dlltool`; builds the C that yo v0.2.93 emits for a program on
  each of the two heaps; and runs every result. In the empty image it compiles, links and runs that emitted C.
- It builds yo v0.2.93 itself from the released `yo.c` (138 MB): 17 to 27 s at `-O0`, 205 to 268 s at `-O2`, and the yo it built
  emits the C that the released one emits.
- With no sysroot, it links an ELF aarch64, a WebAssembly, a PE x86_64, a PE aarch64 and a Mach-O arm64 file. The
  Mach-O file carries an ad hoc signature without being asked. None of those five was run.
- The executable has no `INTERP` and no `DYNAMIC` header and no undefined symbol: it needs the kernel, `/proc`
  (mounted in every container) and, for one command that compiles and links, a directory for temporary files.

**Stage S1** (LLVM 22.1.8; run 52080802529 built `yo-cc`, run 52100556076 the rest, both by hand):

- `yo-cc` on free runners: x86_64 148 min, 106.6 MB raw, 26.3 MB packed; arm64 73 min, 100.1 MB raw, 23.7 MB packed.
- The libraries: glibc and the kernel's headers 6 min, everything else 2 min, packing both hosts 3 min.
- Two runs of the workflow (52100556076 and 52100601701, one `yo-cc`) gave the same two archives, byte for byte. A
  build on another machine gave the same musl, glibc stubs, builtins, wasi-libc and mimalloc objects.
- `prove-yo-cc.sh` passes on both architectures on `debian:stable-slim`, Alpine and an image with no file: S0's list with
  the toolchain's own libraries, a program for each of the four Linux targets and for `wasm32-wasip1`, and on glibc each
  of the five sanitizers finds its fault and names the line.
- `yo.c` of v0.2.94 (153 MB) builds in 20 to 22 s at `-O0` and 200 to 228 s at `-O2`, and that yo emits the C that the
  released one emits.
- G-T, run 52187793660: 24 of 24 jobs green, both architectures, `debian:stable-slim` and Alpine. The language suite and
  std's tests are 8,385 tests on Debian and 8,383 on Alpine, where two that need a leak verdict are skipped. `yo` compiles
  `src/main.yo` with the toolchain at `-O2` in 745 to 1,212 s, of which the C is 490 to 886 s.
- The first runs of G-T were red on three faults outside the toolchain: `Command.current_dir` in a static program, a leak
  of an aborted `UnixListener.accept`, and a test that expected an aligned buffer. All are fixed.
- musl gives a thread 128 KiB of stack unless the executable says more, and lld's threads need more for ThinLTO
  ([issue](../../issues/fixed/2027-01-02-the-bundled-linker-dies-on-a-long-loop.md)). `yo-cc` has 8 MiB for it from 22.1.8-4, whose
  Linux archives are those of 22.1.8-3 with that one field changed (`scripts/toolchain/thread-stacks.py`, run 53269369836). The id is one
  for all hosts, so the macOS and Windows archives are the same files under the new name.
- `yo toolchain install` over the network, x86_64: 13 to 15 s, direct and through a proxy. A download that is cut off is
  refused and leaves nothing behind.

**Stage S2** (LLVM 22.1.8; a Mac mini M4 with macOS 26.6.2):

- `yo-cc` (`scripts/toolchain/build-yo-cc-macos.sh`), six jobs: arm64 16 min and 84.8 MB raw, x86_64 20 min and 93.0 MB raw, built on
  the same arm64 Mac.
- The archives of 22.1.8-3: 38.1 MB (arm64) and 42.9 MB (x86_64), 9,060 files each. `assemble.py --check` finds an origin and a
  licence for each file, none of Apple's, and no path of a home directory.
- Nothing of x86_64 has run yet: that Mac is arm64 and has no Rosetta. The Intel archive has the same file names as the arm64 one, its
  `yo-cc` has a valid signature and needs macOS 11 and the system's libraries alone, and the arm64 `yo-cc` links with its libraries:
  C, IR, ThinLTO, an archive, debug information, the three sanitizers and mimalloc's object.
- `gate-macos.sh` with Apple's compiler and linker hidden from its process: with the arm64 archive, `bare`, `cc`, `smoke`, `self`
  (`yo` compiled whole in 618 s, and it checks `./src`) and the language suite with std's tests (8,595, none failed) pass on one commit.
  GitHub's runners, with Xcode moved away, have not run it.
- `yo install` needs a `git` for a dependency from git. A Mac without the Command Line Tools has none, and the bundled toolchain
  does not change that.

**Stage S3** (LLVM 22.1.8; run 52805880234 built `yo-cc.exe`, run 52836843406 the archives, both on Linux x86_64 runners):

- `yo-cc.exe` by our own Linux `yo-cc` (`scripts/toolchain/build-yo-cc-windows.sh`), with LLVM's libc++ linked in. x86_64: 56 min
  to compile, 102.2 MB raw, 25.0 MB packed. arm64: 81 min, 90.3 MB raw, 21.8 MB packed. Each loads Windows' own DLLs alone.
- The archives: 41.6 MB (x86_64) and 38.4 MB (arm64), 335 and 323 MB unpacked, 9,045 files. The libraries of all targets are
  those of the Linux archive of 22.1.8-3.
- The C that Yo emits, with mimalloc's object, links with ThinLTO and a PDB for both architectures.
- G-T on hosted Windows runners with Visual Studio, the Windows SDK, LLVM and MinGW moved away (run 52880942337): `cc`, `smoke` and
  `self` pass on both. The C of `src/main.yo` (190 MB) builds at `-O2` in 461 s (x86_64) and 419 s (arm64), and that `yo` checks `./std`.
- The language suite and std's tests, in four parts of 12 to 24 minutes: 8,574 of 8,575 pass on arm64 and 8,568 on x86_64. One test on
  both took every Windows for MSVC. Six on x86_64 showed that a `longdouble` had 53 bits and printed wrong
  ([issue](../../issues/fixed/2026-12-31-a-longdouble-on-x64-mingw-w64-has-53-bits-in-a-new-thread-and-prints-wrong.md)).
- **G-T is green on both** with those repaired: run 52985693393 on d02d88caee, ten jobs, the archives of run 52836843406 and the
  `yo.exe` of run 52981233801. All 8,738 tests pass on each architecture. The C of `src/main.yo` built at `-O2` in 429 s (x86_64) and
  508 s (arm64).

**Not measured, not verified:**

- `yo-cc` was built for the two Linux hosts only. Its build time and size on the four other hosts, and whether the
  multicall build works on Windows, are S2's and S3's to measure.
- The oldest kernel `yo-cc` runs on. The machines had 6.18 and 7.0.
- Zig's mechanisms (the stub objects, the on-demand builds) are from its documented behaviour; only its tree was
  read.
- The sizes of the macOS and Windows sysroots are estimates from Zig's sources and Rust's packages.
- The test suites ran on the Linux targets, each on its own architecture (S1), and on macOS arm64 (S2).
- `yo toolchain install` over the network on arm64, and `install.sh` with a release that pins the archives.
- The runners' core counts, the job limit and that hosted runners are free for a public repository are from
  GitHub's documentation, from memory. Windows containers on the arm64 runner are not checked.
- Emscripten with `yo-cc` as its LLVM, and the x64 Emscripten package on Windows arm64, are untried, and stay so:
  the fetch is dropped (VERDICTS-140).
- mimalloc's object is not one per target for every build mode (R: `src/cli.yo`): the optimization level, `-g`, the
  sanitizer, `-D` and `--cflags` of the program all reach `static.c`. The shipped object serves the plain optimized
  build; the object cache serves the others.
- The licence statements are readings of the texts.

## 12. What the maintainer may want to overturn

1. **Decided on 2026-12-30: `libSystem.tbd` and the darwin headers are not shipped** (§5.5). macOS keeps needing the
   Command Line Tools, and the bundle there supplies clang, lld and the Linux libraries.
2. **The default target of a Windows host becomes `-gnullvm`** (BT-D5). The other honest choice is to keep `-msvc`
   as the default and accept that a clean Windows machine must pass `--target` or install the Build Tools.
3. **glibc 2.31 as the one baseline** (§5.2), and not Zig's any-version stubs.
4. **Built libraries and not sources** (§5): about 10 MB more download for no libc recipe inside `yo`.
5. ~~**Emscripten as a fetched component** of 264 to 709 MB and not a smaller one of ours (§5.6).~~ Overturned on
   2027-01-01: it is not fetched at all, and the target goes (VERDICTS-140).
6. **TLS stays on the machine's OpenSSL** (§5.3). The self-contained route is the one mimalloc took: a TLS library
   vendored as C source and compiled per target. It is std's decision and is in no stage here.
7. **The pin, 22.1.8**, and the rule that a bump is at most one for an LLVM major.

## 13. What changes in other documents

- `plans/DECISIONS.tsv`: rows `BUNDLED_TOOLCHAIN.BT-D1` to `BT-D8`; `LLVM_BACKEND.LB-D9` amended.
- `plans/ROADMAP.md`: the paragraph on the toolchain, and the list of what follows v0.3.0.
- `plans/backlog/LLVM_BACKEND.md` §3.9: the bundle's paragraph points here.
- When each stage lands: `docs/*/INSTALL.md`, `docs/*/BUILD_SYSTEM.md` and `docs/*/WASM.md`, the pack, `yo --help`,
  `plans/reference/TARGET_TRIPLES.md` (the two triples), `scripts/install.sh` and `install.ps1`,
  `.github/instructions/release.instructions.md`.
