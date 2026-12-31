# VERDICTS-141: Linux without a C library is a target a program asks for, not the default

**Status: decided by the design adviser on 2027-01-01, at the maintainer's request; the maintainer may overturn any
point, and part 5 names the one that has a legal side.** The maintainer asked that day: "Should no libc come together
with freestanding? Can you also plan that?" This rules on the rest of
[`NO_LIBC_BY_DEFAULT`](../backlog/NO_LIBC_BY_DEFAULT.md) after
[`VERDICTS-140`](VERDICTS-140-wasm-without-emscripten-and-the-floor.md) took four of its phases for the floor of
[`FREESTANDING`](../backlog/FREESTANDING.md). Nothing was built with it. Registry rows:
`NO_LIBC_BY_DEFAULT.not-default`, `.linux-none`, `.licences`; it amends `FREESTANDING.FS-D3` and `FS-D5`.

**M** marks a fact measured on 2027-01-01 on a Linux x86_64 machine (WSL2, loaded; part 7 has the commands). **R**
marks a fact read that day in the tree at `94a6aa1c51`. **K** marks a fact known from public documents and not read
again that day. *Judgment* marks an assessment. Licence statements are what the texts say, not legal advice.

## Summary

1. **Together, in one order, but not as one campaign.** The floor comes first (F1 to F4). Linux without a C
   library then becomes **one more floor target**, `x86_64-unknown-linux-none` and `aarch64-unknown-linux-none`,
   with an OS under it. One phase table serves both plans; it is in FREESTANDING §8.
2. **"No libc by default on Linux" is no longer the aim.** The default of a Linux host stays as it is. The
   self-contained build is static musl, which the bundled toolchain makes one flag. P9 (the flip), the
   `--libc auto|on|off` flag (D1) and the automatic opt-in by referenced symbol (D10) are void.
3. **Why (M).** A static musl hello starts as fast as Zig's libc-free one (1.5 to 1.65 ms against 1.46 to
   1.74 ms; glibc dynamic 3.8 to 4.3 ms). It is 40.7 KB stripped against Zig's 4.9 KB, and about 34 KB of that
   is the `printf` family, which the floor's F1 and F2 remove anyway. musl's speed gap is the heap and `mem*`:
   6.2 s becomes 2.4 s with mimalloc and Yo's own `memcpy` family, faster than default glibc (3.2 s).
4. **What no libc would cost, for ever:** Yo's own threads, thread-local storage, start-up and vDSO reader on
   every architecture (a clock read is 44 ns through the vDSO and 520 ns as a system call, M); two bodies of
   every OS function in std; tests that run on libc (ASan is `yo test`'s default, R) while users ship without
   it; and a program that changes its whole runtime because one C symbol is referenced. That last rule is
   implicit, and "explicit over implicit" is younger than the plan.
5. **Linux without libc in three stages.** LN1 (scheduled, M, target v0.3.5): console, heap, arguments, exit;
   one thread; no files. LN2 (on a named program): files, sockets and tasks, the C runtime over a system-call
   seam. LN3 (on a named program): threads. A C symbol reached there is FREESTANDING's coded refusal.
6. **Each old phase:** P0 valid as LN1's seam; P0b changed (a `_start`, no thread, no TLS until LN3); P1 void;
   P2 is F1; P3 is F2, changed (parsing is written in Yo); P4 and P4b valid as LN2; P5 and P6 valid as LN3; P7
   changed (its two S2s are fixed another way; it comes with LN2 if needed); P8 is F2, changed; P9 and P10 void.
7. **One small piece may start at once:** Yo's own `memcpy` family for static musl programs on x86_64 (S), and
   F1, P3 and FP, as VERDICTS-140 said.
8. **macOS** always links libSystem. **Windows** keeps the UCRT; "Windows without the CRT" (P10) is dropped.
9. **One point has a legal side, so the maintainer should see it.** Vendoring musl's libm into every program
   would put an MIT notice duty on every binary a user ships, where today the runtime and std ask for nothing
   (R). So FS-D5 of VERDICTS-140 is amended: a hosted target keeps its platform's libm, and the vendored subset is
   linked only where there is no C library. For the same reason float parsing is written in Yo over `std/big-nat`
   and not vendored from musl, and Ryu is ported under its Boost licence, which asks nothing of a binary.

## 0. What was measured and read

### 0.1 Measured

The compiler is one built from the v0.2.99 tree (it reports 0.2.98), with the bundled toolchain `22.1.8-3`.

| # | Probe | Result |
| --- | --- | --- |
| N1 | A Yo hello (`println`), stripped | glibc, dynamic, PIE: **7,680 B**. Static musl (`--target x86_64-unknown-linux-musl`): **40,728 B** (text 38,392; the same program's own text in the glibc build is 4,286) |
| N2 | The same hello with no libc: C with a raw `syscall`; Zig 0.16 `ReleaseSmall` | 752 B; 4,912 B |
| N3 | Start time, 2,000 spawns each, two rounds | raw C 0.90 to 0.95 ms; Zig 1.46 to 1.74 ms; **Yo static musl 1.52 to 1.65 ms**; Yo glibc dynamic 3.83 to 4.35 ms |
| N4 | What the glibc hello imports | 21 symbols: `__libc_start_main`, `abort`, `fflush`, `fprintf`, `fputc`, `fwrite`, `stdout`, `stderr`, `malloc`, `free`, `getenv`, `strtol`, and five `pthread_*` for the main wrapper's large stack |
| N5 | An allocating program (20 rounds of 100,000 strings into a list and a map, numbers formatted into each) | glibc 3.2 s; glibc with `Mimalloc` 1.9 s; static musl **6.2 s**; static musl with Yo's `musl-fastmem` 4.3 to 4.7 s; static musl with `Mimalloc` 3.6 s; static musl with both **2.3 to 2.5 s** |
| N6 | `clock_gettime`, 2 million calls | 44 ns through libc (the vDSO); 520 to 535 ns as a raw system call |

### 0.2 Read

| # | Where | Fact |
| --- | --- | --- |
| S1 | `src/cli.yo` | No `--libc` flag exists. `yo test` runs under ASan by default with the bundled compiler. `-lm -pthread` are on every POSIX link line |
| S2 | `src/codegen/functions/generation.yo` | The main wrapper still starts a thread with a 1 GiB stack through `pthread_create`, on every program |
| S3 | `src/codegen/async/` | Seven `syscall(...)` sites; the io_uring layer is Yo's own. `getaddrinfo` now runs on a helper thread (`runtime-dns.yo`), so a lookup does not hold the event loop |
| S4 | `std/fmt/display.yo`, `std/string/string.yo`, `std/encoding/json.yo` | Numbers are formatted by `snprintf` and parsed by `atof` and `strtoll` |
| S5 | `scripts/musl-fastmem.c`, `release.yml` | Yo's own `memcpy`, `memmove` and `memcmp` exist and are linked into the release's static musl compiler only. A user's musl program gets musl's |
| S6 | `plans/reference/THIRD_PARTY_LICENCES.md` | "In a program that a user compiles: the runtime and `std` ask for nothing. mimalloc, a static musl, the Unicode data and the WHATWG names ask for their notice" |
| S7 | `plans/backlog/BUNDLED_TOOLCHAIN.md` | musl and glibc 2.31 stubs are in the bundle, so a static musl build needs nothing installed, and a glibc build does not depend on the host's glibc version. No sanitizer on musl (BT-D6) |
| S8 | `NO_LIBC_BY_DEFAULT.md` §1.5 | The plan itself: "Binary size is not this plan's motivation". Its motives were no libc version coupling, no NSS or locale in std, one formatting and one libm everywhere, and a seam for freestanding |

## 1. Together or not

**One order, two plans, one table.** The floor is built first because both need it and wasm needs it soonest.
Linux without libc follows as a floor target. It is not a second campaign with its own twelve phases.

**Where the seam is one thing, and where forcing it would be wrong.**

| Piece | One thing? | How |
| --- | --- | --- |
| The panic sink | **yes** | F1's record, then the console if there is one, then the end. The end differs: a trap on a bare target, `SIGABRT` to itself on Linux, so the exit status matches a hosted program's |
| The console writer | **yes** | P2's owned writer writes to a sink. Hosted: the descriptor through libc. Floor: the root's `global_console`. Linux without libc: `LinuxConsole`, a `write` system call |
| Formatting, parsing, `mem*`, libm, compiler-rt | **yes** | F1 and F2 |
| The heap's page source | **yes** | F4 writes the growing TLSF once over a small `PageSource` trait. `WasmHeap` asks `memory.grow`; `LinuxHeap` asks `mmap`. A static region is the third source |
| The entry | **the shape, not the code** | `yo_start` is one thing. What calls it differs: the loader on wasm, a reset handler on a board, and on Linux a `_start` that reads `argc`, `argv`, `envp` and the auxiliary vector from the stack. The main wrapper's 1 GiB thread is hosted only: forcing it on the floor would bring threads in |
| Thread-local storage | **no** | The floor has one thread and no TLS. Linux needs a TLS block and a thread pointer only when it has threads (LN3). An abstraction over both would serve one user |
| The executor | **no, on purpose** | A target with no loop of its own takes `global_io` (the browser's `JsLoop`, a board's loop). Linux at LN2 has the native runtime, the C io_uring loop over the seam, so `main(io : Io)` works there with no declaration. A second io_uring loop written in Yo for the sake of one seam would be the "async runtime in Yo", which the roadmap lists as research |
| The system-call layer | **Linux only** | P0's wrappers in the runtime's C unit, two architectures, reached from std as runtime entries. FS-D2's table then knows which entries a target provides |
| Threads | **Linux only** | P5 and P6, at LN3 |

## 2. Is "no libc by default on Linux" still the right aim?

**No.** The decision: a Linux program links its C library by default, and no release changes that. Linux without
a C library is a target named by its triple.

**What changed since 2026-10-22.**

| Then | Now |
| --- | --- |
| a static build needed musl's files on the machine | the bundled toolchain carries musl; `--target x86_64-unknown-linux-musl` is all it takes (S7) |
| a glibc build was tied to the host's glibc | glibc 2.31 stubs in the bundle (S7) |
| formatting, parsing and libm would be owned only by this plan | the floor owns them for every target (F2) |
| a seam for freestanding was this plan's P10 | FREESTANDING has its own seam (VERDICTS-140) |
| DNS blocked the event loop | fixed in v0.2.99 by a helper thread (S3) |
| the allocator was a compile flag | the root declares `global_allocator` |
| "explicit over implicit" was not yet stated | stated 2026-11-21, and LB-D9: a build does not change by what it finds |

So of the plan's four motives (S8) three are met without it. What is left is "no libc inside the binary" for its
own sake.

**Weighed against static musl.**

| | Static musl, as it can be | No libc by default |
| --- | --- | --- |
| Size of a hello | 40.7 KB today (N1). About 34 KB of it is what the runtime's `fprintf`, `fwrite` and `malloc` pull in; F1 and F2 remove the `printf` family for every target. *Judgment:* 15 to 20 KB after them | 5 to 10 KB (*judgment*, from N2 and the runtime's 4.3 KB) |
| Start time | 1.5 to 1.65 ms, equal to Zig's libc-free hello (N3) | the same |
| Speed | musl's heap and `mem*` are the gap (N5). With `Mimalloc` and Yo's own `mem*`: 2.4 s, against glibc's 3.2 s and glibc with `Mimalloc` 1.9 s. *Judgment:* much of the rest is musl's `snprintf`, which F2 takes out of the path | it would need the same two things, a heap and `mem*` of its own. No libc is not what makes it fast |
| C libraries (OpenSSL for HTTPS, raylib, any `c_include`) | work | every such program is a libc program again. Under D10 the build flips by itself when a C symbol is referenced: the threads, the start-up and the heap of a program change because of one import |
| Sanitizers | none on musl (BT-D6); tests run on glibc with ASan | none; and the default a user ships would be the build the tests did not run (S1) |
| PIE | musl's start files do it | Yo's start-up must relocate itself, on each architecture |
| Clock | the vDSO, 44 ns (N6) | 520 ns, or Yo's own reader of the vDSO's ELF image |
| Thread-local storage beside a foreign libc | one libc owns it | a Yo library linked into a C program, or a plugin that loads libc, has two thread models in one process; a libc call from a thread libc did not make can crash. So every library build would be libc mode by rule |
| Upkeep | none of ours: musl's maintainers | start-up, TLS, `clone` and `futex` threads, thread exit, signal return, stack guards, the vDSO: ours, for each architecture, in emitted C that the prover does not reach |
| std | one body for each OS function | two, chosen at compile time, tested twice |

**Reasons, in order of weight.**

1. **It would make the default the less tested build.** Yo exists to guarantee programs that models write. A
   default whose runtime the sanitizers cannot see works against that.
2. **Its automatic opt-in is implicit.** One referenced symbol changes the runtime under a program. D10 was the
   plan's own answer to C libraries, and it is the kind of rule the maintainer has since ruled out.
3. **Nothing measured asks for it.** Start time is equal. Speed is the heap and `mem*`. Size is a few tens of
   kilobytes, and the plan said itself that size was not its motive.
4. **The upkeep is permanent and sits outside what Yo proves.** Proof work and compile time come first.

**Rejected.**

- *Static musl as the default target of a Linux host.* System libraries on a glibc machine are built for glibc,
  so `build.system_library` would break, and tests need glibc's sanitizers. The default stays the host's.
- *Dropping Linux without libc altogether.* The floor makes its first stage cheap, it is a floor target that CI
  runs natively on two architectures, and a small static tool with nothing in it but Yo is worth having when
  someone asks for it by name.
- *`Mimalloc` as the default heap on musl.* "Without a declaration the heap is the C library's" is one rule for
  every target. The manual says what a static musl program should declare.

**What would change my mind.** A user whose program cannot ship because of musl (its notice, a fault, a
missing architecture). A measured gap that the heap, `mem*` and F2 do not close. Or the maintainer's word that a
libc-free binary is part of what Yo is, whatever it measures: then LN2 and LN3 get release numbers, and the
default still should not flip before the sanitizers can see that runtime.

## 3. The phases

### 3.1 What a Linux target without libc is

`x86_64-unknown-linux-none` is Rust's spelling (K). `aarch64-unknown-linux-none` follows the same grammar; Rust
has no such target today (K). The env word `none` joins `gnu` and `musl`.

It is a floor target (FREESTANDING): the root declares `global_allocator`, a reached C symbol is FS-D2's refusal
with the capability `c library`, and no sanitizer exists for it (an error that says so, as BT-D6 does for musl).
It is reached by `--target`, never by a flag and never by itself.

| Stage | A program has | Is |
| --- | --- | --- |
| **LN1** | the floor's std; `LinuxConsole`; `LinuxHeap`; arguments and environment; `exit`; random bytes; a clock by system call. One thread. No files, no sockets, no `Io` unless the root declares one | P0's wrappers and a `_start` |
| **LN2** | files, sockets, timers, processes, `io.async`: the native `Io`, with no declaration. The clock through the vDSO. Local time is UTC. One thread | P4 and P4b; P7 if the program resolves names |
| **LN3** | `std/thread`, the parallelism runtime, thread-local storage | P5, P6, the TLS half of P0b |

### 3.2 Every phase of the old plan

Checked against the tree at `94a6aa1c51`. Line anchors in the old plan are stale throughout: the files were
renamed to kebab-case and have moved; the greps of its §1 are run again when a stage starts.

| Phase | Verdict | Now |
| --- | --- | --- |
| P0: the system-call seam, gated headers, own `mem*`, the `--libc` flag | **split.** The gating and `mem*` are F1. The wrappers (x86_64, aarch64, an errno slot of the seam, Yo's own table of system-call numbers) are **valid** as LN1. The flag is **void**: the triple names the target | F1, LN1 |
| P0b: start-up and TLS | **changed.** LN1 has a `_start` that calls `yo_start` and runs `main` on the kernel's stack: no thread, no TLS, no `YO_MAIN_STACK_MB`. TLS comes with threads | LN1, LN3 |
| P1: mimalloc over the seam | **void.** The heap is declared: `LinuxHeap`. mimalloc needs pthreads (R: the old plan's §1.1). A threaded heap is LN3's question, answered by measurement then | |
| P2: the panic sink, the console writer | **valid**, for every target | F1 |
| P3: formatting and parsing | **valid, changed.** Printing: Ryu ported to Yo. Parsing: written in Yo over `std/big-nat`, with the exact fast path for short inputs; **not** musl's `strtod` (part 5). Its two S2s are closed, so it is no longer urgent, but F2 needs it | F2 |
| P4: the runtime's libc calls move to the seam | **valid** | LN2 |
| P4b: std's OS modules move to the seam | **valid** | LN2 |
| P5, P6: threads, mutex and condition, the thread-exit hook | **valid** | LN3 |
| P7: Yo's own DNS resolver | **changed.** Both S2s that made it "may start now" are fixed by the helper thread (S3). It is needed only by a Linux program without libc that resolves names | with LN2, if its program needs it |
| P8: libm; the local UTC offset | **changed.** libm: the vendored musl subset is linked only on a target with no C library (part 5). The offset: UTC on such a target, and `localtime_r` elsewhere as today; reading zone files is a later request | F2, LN2 |
| P9: the flip | **void** | |
| P10: Windows without the CRT | **void** (part 4) | |
| D1 (a link mode), D10 (automatic opt-in), Q1, Q6, Q7 | **void** | |
| D2 (mimalloc as the default heap without libc) | **void**: the root declares the heap | |
| D3 (sanitizers imply libc) | **changed**: no sanitizer on `-linux-none`; asking is an error | |
| D4 (number printing and parsing) | **changed**: as P3 above | |
| D5 (libm in both modes) | **changed**: as P8 above | |
| D6 (the resolver is the default in both modes) | **void**: `getaddrinfo` on a helper thread is the hosted answer | |
| D7 (own start-up, threads, TLS) | **valid**, staged as LN1 and LN3 | |
| D8 (per OS), D9 (the compiler stays hosted) | **valid** | |

### 3.3 The one table

It is FREESTANDING §8, and NO_LIBC's §4 points to it. The wasm phases stay in DIRECT_WASM_BACKEND §9. Every gate
is one commit with every listed check green. Sizes are judgment. A release is a target.

| Id | What | Needs | Gate | Size | Release |
| --- | --- | --- | --- | --- | --- |
| **M1** | Yo's own `memcpy`, `memmove` and `memcmp` are linked into every `x86_64-unknown-linux-musl` program, as the release's compiler has them today. The manual says that a static musl program should declare `Mimalloc` | | the allocating benchmark of N5 within 1.5 times the glibc build with the same heap; `nm` shows the runtime's `memcpy`; the musl leg green | S, 1 to 2 days | may start at once; v0.3.1 |
| **F1** | the runtime's C unit links no libc when the target has none; one panic sink; a single-thread define | | as VERDICTS-140 | M | v0.3.3; may start at once |
| **F2** | numbers printed and parsed in Yo (P3); the libm subset for targets with no C library (P8) | | round trip of every finite value of the corpus, shortest form; a differential corpus against libc; the subset within 1 ULP of glibc on a value corpus, differences listed | M to L, and M | v0.3.3 to v0.3.4; P3 may start at once |
| **F3** | the refusal by reachability and the generated table | F1 | as VERDICTS-140 | M | v0.3.4 |
| **F4** | the heap on the floor: the required declaration, `NoHeap`, the growing TLSF over a `PageSource`, `WasmHeap` | F1 | as VERDICTS-140 | S to M | v0.3.4 |
| **W4b** | `wasm32-unknown-unknown` | WL, F1 to F4 | DIRECT_WASM_BACKEND §9 | M | v0.3.4 or v0.3.5 |
| **LN1** | `x86_64-unknown-linux-none` and `aarch64-unknown-linux-none`: the wrappers, `_start`, `LinuxConsole`, `LinuxHeap`, arguments, `exit` | F1, F3, F4 | the floor's four programs run natively on the x64 and arm64 runners; `file` says static, `nm -u` is empty, the link line has `-nostdlib`; a reached C symbol is the coded refusal (a CLI case); the stripped hello is no larger than the static musl one, and its size is recorded | M | v0.3.5 |
| **FA**, **FP**, **F5**, **F6** | as VERDICTS-140 | | | | |
| **LN2** | files, sockets, timers, processes and tasks on `-linux-none` (P4, P4b; the vDSO clock; P7 if needed) | LN1; **a program someone means to ship there that needs them, named in the PR that starts it** | the file, network and process files of the language suite green on `-linux-none`, with the same output as the glibc build; `strace -c` shows only expected calls | M to L, twice | none: on its trigger |
| **LN3** | threads on `-linux-none` (P5, P6, TLS) | LN2; a named program that needs threads | the thread, sync and parallelism files green there; a threaded leak corpus clean | L and M | none: on its trigger |

**What may start at once, beside the proofs and compile time:** M1; F1; P3 of F2; FP (the 32-bit twin of check
erasure, with step KE). Nothing here holds v0.3.0.

## 4. macOS and Windows

| OS | Decision |
| --- | --- |
| macOS | **libSystem, always** (D8 stands). Apple does not promise its system-call numbers. It gets F1's sink and F2's formatting, so numbers print the same there |
| Windows | **The UCRT stays**, under both `-gnullvm` and `-msvc`. It is part of Windows since Windows 10 (K), so nothing is installed for it and a program does not carry it. **P10 is dropped.** The runtime's file model on Windows is the CRT's (about 55 sites, R: the old plan's §1.1); moving it to Win32 handles would be a rewrite of the largest runtime template with no measured gain. Windows gets F1 and F2 as well |

*What would change my mind about Windows:* a measured start time or size that the UCRT causes, or a target that
has no UCRT.

## 5. Licences

| Piece | Licence | Where it would be | What must ship with it |
| --- | --- | --- | --- |
| **musl's libm subset** (about 55 functions) | MIT for musl as a whole; many files carry Sun's notice from FreeBSD's msun ("freely granted, provided that this notice is preserved"); `exp`, `log`, `pow` and their kin are Arm's optimized routines, MIT (K: read the files' headers again when they are copied) | C source in Yo's tree and archives; object code in a program **only on a target with no C library** | In Yo: each file keeps its header; musl's `COPYRIGHT` text is §1 of `THIRD-PARTY-NOTICES.txt` already, and the section names the vendored files; a row in `THIRD_PARTY_LICENCES.md`; a line in `check-notices.sh`. In a user's floor binary: musl's notice, as a static musl program carries it today. The manual's "Licences of what a program contains" says so |
| **musl's `strtod`** | MIT | **not vendored** | nothing: parsing is written in Yo |
| **Ryu** (Ulf Adams), ported to Yo with its tables | Apache-2.0 **or** Boost-1.0, at the taker's choice | `std/fmt`, so every program that prints a float | **Taken under Boost-1.0.** The Boost text and Ryu's copyright in the source file and in `THIRD-PARTY-NOTICES.txt`; a row and a check line. **Nothing in a compiled program:** Boost exempts "machine-executable object code generated by a source language processor". Under Apache-2.0 every user's binary would owe the licence text, so the choice matters |
| **compiler-rt builtins** | Apache-2.0 with the LLVM exception | the toolchain archive; object code in programs | LLVM's licence in the archive's `NOTICES/` (there today, R). Nothing in a compiled program: the exception covers portions embedded by compiling |
| **Yo's own `mem*`** (`scripts/musl-fastmem.c`) | Yo's | the runtime | nothing |
| **mimalloc** | MIT | as today | as today: its notice, when a program declares it |
| **Linux's system-call numbers** | facts of the ABI | Yo's own table for two architectures | nothing. The kernel's headers are not copied; their syscall note would allow use in any case |
| **A vDSO reader** (LN2) | to be written, not copied from Zig (MIT) or Go (BSD) | the runtime | nothing |

**The point with a legal side.** VERDICTS-140's FS-D5 said "libm is the vendored musl subset in C on every
target". Read against S6, that would add musl's notice to **every** program that calls `std/math`, on every
platform, where today a hosted program's runtime and std ask for nothing. I amend it: a hosted target binds its
platform's libm as today, and the vendored subset is linked only where no C library exists. The cost is that the
last bits of a result may differ between platforms, as they do today. The other way (one libm everywhere, one
more notice in every shipped binary) is the maintainer's to choose if identical math matters more; nothing else
in this ruling depends on it.

A build that links work by others into a program (musl, wasi-libc, mimalloc, the libm subset) should write their
notices beside the artifact, so that a user can ship them without reading this table. It is small and belongs
with F2.

## 6. What changes in the documents

| Document | Change |
| --- | --- |
| `plans/verdicts/VERDICTS-141-…` | this ruling |
| `NO_LIBC_BY_DEFAULT.md` | a new head: the ruling, what Linux without libc is, the status of every phase and decision, the licences; §4 points to the one table |
| `FREESTANDING.md` | FS-D3 gains the two Linux triples; FS-D5 is amended; §6 and §8: the one table with M1, LN1, LN2, LN3; the `PageSource` under F4 |
| `ROADMAP.md` | theme 6; "Not in it"; "Not in 0.3.x" loses "Windows without the CRT" |
| `SERIES_0_3.md` | its theme 6, the P7 line, the two rows that name P9 and P10 |
| `DECISIONS.tsv` | `NO_LIBC_BY_DEFAULT.not-default`, `.linux-none`, `.licences`; `FREESTANDING.FS-D3` and `FS-D5` amended; the baseline rises by three |
| `USER_DEFINED_IO_EXECUTORS.md` | one row: Linux without libc has the native `Io` from LN2 |
| `VERDICTS-140` | a dated line on top: FS-D5 is amended by VERDICTS-141 |

## 7. How to repeat the measurements

`T` is the directory of the bundled toolchain (`yo toolchain path`).

```bash
# N1: the hello of both builds, then `strip` and `ls -l`
yo compile hello.yo --cc bundled --optimize 2 -o hello-gnu
yo compile hello.yo --cc bundled --target x86_64-unknown-linux-musl --optimize 2 -o hello-musl
nm -D -u hello-gnu                      # N4

# N2: no libc. raw.c is a `_start` that makes the `write` and `exit_group` system calls by inline assembly.
$T/bin/yo-cc clang --target=x86_64-unknown-none -O2 -ffreestanding -c raw.c -o raw.o
$T/bin/yo-cc ld.lld -static -e _start -s raw.o -o hello-raw
zig build-exe hello.zig -O ReleaseSmall -fstrip     # main calls std.os.linux.write

# N3: a C program that runs a binary 2,000 times through posix_spawn with its output closed, and divides.

# N5: alloc.yo fills an ArrayList(String) and a HashMap(String, i32) with 100,000 formatted strings, 20 times.
# The mimalloc builds add `global_allocator :: Mimalloc;` to the root.
$T/bin/yo-cc clang --target=x86_64-unknown-linux-musl --sysroot=$T/sysroot/x86_64-unknown-linux-musl -O2 \
  -fno-builtin -c scripts/musl-fastmem.c -o fastmem.o        # -fno-builtin: without it memcpy calls itself
yo compile alloc.yo --cc bundled --target x86_64-unknown-linux-musl --optimize 2 --cflags "$PWD/fastmem.o" -o a

# N6: 2 million clock_gettime(CLOCK_MONOTONIC) calls, then 2 million syscall(SYS_clock_gettime, ...).
```
