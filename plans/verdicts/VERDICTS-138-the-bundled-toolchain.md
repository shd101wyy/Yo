# VERDICTS-138: Yo bundles its own clang and lld, with the C library of every target it supports

**Changed on 2026-12-30: the maintainer overturned the darwin set. `libSystem.tbd` and the darwin headers are not shipped,
and a macOS program needs Apple's Command Line Tools ([`BUNDLED_TOOLCHAIN`](../backlog/BUNDLED_TOOLCHAIN.md) §5.5). The
text below is the record of 2026-12-25.**

**Status: decided by the design adviser, 2026-12-25, on a goal and a shape the maintainer had already decided; the
maintainer may overturn any point ("What the maintainer may overturn" lists them).** The plan is
[`BUNDLED_TOOLCHAIN`](../backlog/BUNDLED_TOOLCHAIN.md). This file holds the ruling and its reasons. It amends
`LLVM_BACKEND.LB-D9`, which said "no toolchain is bundled before v0.3.0".

The maintainer wrote on 2026-12-25: "I dont want user to install separate C compiler", "lets work the same way [as
Zig]. Please note we need support all the platforms we currently supported", and, on the coordinator's
recommendation of a pinned Zig as the first bundle, "Lets bundle our own clang and linker like zig did".

So neither "whether" nor "Zig or our own" was asked. The questions were the shape, the source, the libraries, the
hard cases, the order, and what is first.

**M** marks a figure measured on 2026-12-25 (the plan's §11 has the commands), **R** a fact read from the tree or a
named source, **E** an estimate that stage S0 replaces, *Judgment* an assessment. Nothing was built.

## The ruling

1. **The bundled toolchain is the default driver on every host**, whether or not a system compiler is installed.
   `--cc clang|gcc|zig|emcc|cc` names a system compiler and its own libraries. A missing toolchain is an error with
   its remedies, never a quiet use of whatever is on `PATH`.
2. **`yo` links no LLVM.** The toolchain is a second program: one multicall executable with clang, lld and the
   archive tools over one copy of LLVM, for X86, AArch64 and WebAssembly.
3. **We build it**, from LLVM's source release at a pinned version, on GitHub's free runners, for six hosts. It is
   versioned apart from Yo, and a Yo patch release does not change it.
4. **It is a separate download**, fetched by the installer or on first use against a pinned hash, shared by every
   installed version of `yo` that pins it, and installable from a file on an offline machine.
5. **Each bundled target's C library is in it, built**: musl; glibc 2.31 as headers, start files and stubs; mingw-w64
   over UCRT; `libSystem.tbd` and the open darwin headers; wasi-libc; compiler-rt's builtins.
6. **Windows gains `x86_64-` and `aarch64-pc-windows-gnullvm`, and they become the default target of a Windows
   host.** The `-msvc` triples stay and need the machine's Visual Studio libraries, which may not be shipped.
7. **macOS: programs that need only `libSystem` build with no Xcode tools.** A framework or any other part of the
   SDK comes from the machine's Command Line Tools.
8. **Emscripten is fetched on first use of a target that needs it**, from its own servers.
9. **Sanitizer runtimes ship for a host's own targets**, by the table of the plan's §6.
10. **mimalloc is shipped compiled for each target; the runtime templates are not.**
11. **Linux is first.** Then macOS, Windows, and Emscripten with the cross matrix. Each stage has the gate G-T on a
    machine with no C compiler, and none holds a release.

## Why, point by point

**1. The default.** LB-D9 already says a program's backend must not depend on what is installed. The same reason
holds for the compiler: with a search of `PATH`, the same program is built by clang 18 on one machine and by gcc on
the next. Today's search stays only on a host whose stage has not landed.

**2 and 3. One executable, built by us.** LLVM's own binaries are the alternative, and they fail on facts: no macOS
x86_64 build after 20.1.7 (R); Linux binaries that need glibc 2.34 and libstdc++ (M), where Yo's own binary is
static; two copies of LLVM and every target, 46 to 104 MB packed for clang and lld alone (M); no sanitizer runtime
for Windows arm64 (M). A build of our own with three targets and one copy is about 46 MB packed (E). Keeping LLVM
out of `yo` keeps `yo.c` buildable by any C compiler, which the seed chain and the portable source rest on.

**4. Apart from Yo's download.** Yo's own archive is 11 to 18 MB (M) and changes every few days. The toolchain is
65 to 75 MB (E) and changes about twice a year.

**5. Built, with one glibc.** Zig ships sources and builds each libc on first use, for any glibc version. That needs
a recipe for every libc inside the compiler. Shipping them built costs about 10 MB (E) and keeps the recipes in a CI
job. One baseline is enough because the runtime's own floor, a 5.6 kernel, already excludes the distributions
older than glibc 2.31. Measured: the C that Yo emits links against Zig's stubs of 2.31 for both Linux
architectures and runs (M).

**6. Windows.** The MSVC CRT and the SDK may not be shipped (R: the two redistribution lists). mingw-w64 may, and the
C that Yo emits for Windows compiles and links against it for both architectures (M). The default has to move with
it: if `-msvc` stayed the default, a clean Windows machine could not build, which is the goal; and a default chosen
by whether Visual Studio is installed is what LB-D9 forbids. `--cc zig` on Windows already produces this kind of
binary today, under the name of the `-msvc` triple.

**7. macOS.** The C that Yo emits for macOS, linked on Linux against only `libSystem.tbd` and Zig's 553 headers,
runs on macOS 26.6.2 and loads only `libSystem` (M). One header was missing and is not used. Frameworks are not in
Zig's download either.

**8. Emscripten.** It is a compiler distribution with its own LLVM: 264 to 709 MB per host, and none for Windows
arm64 (M). Zig makes none of it. Both wasm targets go through it today (R); `wasm32-wasip1` does not compile against
wasi-libc yet (M).

**10. The runtime.** For a small program the front end takes 21.0 s, all the emitted C with the runtime templates
2.3 s at `-O0` and 3.7 s at `-O2`, and mimalloc alone 15.5 s at `-O2` (M). So mimalloc is worth shipping compiled
and the templates are not, and precompiled templates would turn the sanitizer, the allocator and LTO into variants
or call boundaries.

## The hard cases

| Case | Answer |
| --- | --- |
| The Windows triples are `-msvc`, and the libraries that may be shipped are mingw-w64 | Two new triples, `-gnullvm`, served in full and the default on a Windows host. `-msvc` on request, with the machine's libraries, linked by the bundled `lld-link` |
| macOS without Xcode's tools | `libSystem.tbd` and the open headers are shipped; such a program builds identically on every Mac. Frameworks need the Command Line Tools, and the error says so |
| The SDK licence | Nothing of the SDK beyond what Zig ships. It rests on a licence reading, and is the first thing the maintainer may overturn |
| Emscripten's glue | Emscripten itself, fetched on first use, pinned by hash |
| Thread-local storage | Native on every bundled target: ELF, Mach-O, and COFF with mingw-w64's support code. The runtime links on all of them (M) |
| `std/crypto/tls` | The machine's OpenSSL in a native build, as today; none in a cross build, as today. Self-contained TLS is a library vendored as C source, which is std's decision |
| ASan and MSan, which `zig cc` does not link | Built from compiler-rt by our workflow and shipped for the host's own targets |
| macOS x86_64, with no LLVM binary after 20.1.7 | Built by us on the Intel runner the release already uses |
| An offline machine | `yo toolchain install <file>`; the error for a missing toolchain names the file and its hash |
| A machine with a system clang | The bundled one is used unless `--cc clang` asks |
| Zig moves clang out of its executable | It touches `--cc zig` only |

## What the maintainer may overturn

The plan's §12, in short: shipping the darwin set; the Windows default target; one glibc baseline; built libraries
and not sources; Emscripten as a fetched component; TLS on the machine's OpenSSL; the pin and the bump rule.

## Not verified

The plan's §11 lists it. The three that matter most: no `yo-cc` was built, so its size and build time are estimates;
nothing was run on Windows; and the licence statements are readings of the texts, not legal advice.
