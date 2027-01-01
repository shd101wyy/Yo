# Freestanding: one floor for every target with no operating system

**Status: BACKLOG, decided 2027-01-01, not started.** The maintainer asked for the plan that day ("I think that
will happen anyway in the future so lets plan early") and adopted the ruling
[`VERDICTS-140`](../verdicts/VERDICTS-140-wasm-without-emscripten-and-the-floor.md), whose part H this is. The
reasons, the rejected alternatives and the measurements are there. Registry rows: `FREESTANDING.FS-D1` to
`FS-D5`. The first floor target is `wasm32-unknown-unknown`, whose wasm side (the host interface, the loader) is
the third amendment of [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md).

**Amended the same day by [`VERDICTS-141`](../verdicts/VERDICTS-141-no-libc-is-a-target-not-the-default.md)**, which answers "should no libc come together with
freestanding?": Linux without a C library is two more floor targets (FS-D3, stages LN1 to LN3), the vendored libm
is linked only where the target has no C library (FS-D5), and **§8 is the one phase table of this plan and of
[`NO_LIBC_BY_DEFAULT`](NO_LIBC_BY_DEFAULT.md)**.

**Touches:** TARGET_TRIPLES.rust-triple, LLVM_BACKEND.LB-D9

Both rows are kept. Every new triple is Rust's spelling, and a floor target's default backend is a constant of
the compiler, as every target's is.

**M** marks a fact measured on 2027-01-01, **R** a fact read that day (VERDICTS-140 §0 has both tables).
*Judgment* marks an assessment.

## 1. The decisions

| Id | Decision |
| --- | --- |
| FS-D1 | **A floor target supplies nothing; the root module declares what the program has.** `global_allocator :: <value>;` is required and has no default. `global_console :: <value>;` and `global_io :: <value>;` are optional. A panic records its message at a fixed symbol and traps. The entry is one generated symbol, `yo_start` |
| FS-D2 | **One std, and a refusal by reachability.** A program that reaches a libc symbol or a runtime entry that its target does not provide gets one coded diagnostic that names the std function, the capability, the target and a chain of calls. It is never a link error and never a failure at run time. The list of std modules for each target is generated and checked |
| FS-D3 | **The targets, in this order:** `wasm32-unknown-unknown`, then `aarch64-unknown-none`, then `thumbv7em-none-eabihf` and `riscv32imac-unknown-none-elf`. `x86_64-unknown-none` is not promised. The next toolchain build carries compiler-rt's builtins for all five triples and LLVM's ARM and RISC-V targets. **Linux without a C library is a floor target too** (VERDICTS-141): `x86_64-unknown-linux-none` and `aarch64-unknown-linux-none`, reached by `--target` only, at LN1 after the floor's F1, F3 and F4. They need nothing new in the toolchain |
| FS-D4 | **Volatile access is two builtins on raw pointers**, `ptr.read_volatile()` and `ptr.write_volatile(v)`, inside `unsafe`. There is no `volatile` type |
| FS-D5 | **The floor is built once, from NO_LIBC's pieces.** P0's header gating, P2 (the panic sink), P3 (formatting in Yo) and P8 (libm) of [`NO_LIBC_BY_DEFAULT`](NO_LIBC_BY_DEFAULT.md) are the floor. Yo writes no C library of its own. **Amended by VERDICTS-141:** the libm subset (musl's, vendored as C) is linked only on a target with no C library, and a hosted target keeps its platform's libm, so that a program compiled for a hosted target still carries nobody's notice. Numbers are printed by Ryu ported to Yo under the Boost licence, and parsed by code written in Yo over `std/big-nat`; musl's `strtod` is not vendored |

## 2. The seam

A floor target supplies **nothing**. What a program has there, it declares in its root module.

| Piece | Who supplies it | How |
| --- | --- | --- |
| Memory for the heap | the root | `global_allocator :: <value>;`, **required, no default**. `WasmHeap` asks the engine for pages and `LinuxHeap` asks the kernel (`mmap`): one growing TLSF over a `PageSource` (F4). `Tlsf` and `Bump` take a static region of the root. `NoHeap` fails every allocation, for a program that has none |
| Panic sink | Yo, always | the message's pointer and length go into a record at a fixed symbol, then a trap instruction. It needs nothing, so it works in an interrupt handler and before anything is set up. On Linux without libc the end is `SIGABRT` to itself, so the exit status is a hosted program's |
| Console | the root, optional | `global_console :: <value>;` of a type that implements a small `Console` trait (write bytes to out or to err). With it `print` and `println` work and a panic is written. Without it they are refused at compile time. std ships `LinuxConsole` (a `write` system call) for the two Linux triples |
| Tasks | the root, optional | `global_io :: <value>;` ([`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) §16, step GI). Without it, E0970 |
| Clock, random numbers | nobody | not ambient on the floor. They are values a program passes, or explicit imports (`std/wasm/host` on wasm) |
| Entry | Yo | one C symbol `yo_start`: it runs the module initializers, then `main` if the root has one. On wasm the loader calls it. On an ELF target the board's reset code calls it after it has set the stack. On Linux without libc Yo's `_start` calls it, after it has read the arguments, the environment and the auxiliary vector from the stack |
| Stack | the link | 1 MiB on wasm. On ELF targets the linker script's |

**Why no default heap, and a default panic.** No heap is right everywhere: the size of a region and the source
of pages are the program's to say. A trap is right everywhere, and a program whose author did not think of a
failed check still needs one. A root may later override the end of a panic (`global_panic`, to reset a board);
it is not in the first version because nothing needs it yet.

**Why the console is declared and the clock is not.** `docs/en-US/CAPABILITIES.md` makes printing ambient
because every process has a descriptor. A machine with no OS has none. A declared sink keeps `println` in
portable code with one line in the root. A clock has no such single use: a timer driver is a value.

**What Yo supplies above the seam.**

| Piece | Written in | From |
| --- | --- | --- |
| the allocators | Yo | `std/heap`; `heap.Tlsf` over a static region links no libc today (R). `WasmHeap` is new |
| collections, strings, formatting, parsing, encoding, hashing, regex | Yo | std, after P3 for numbers (printing: Ryu, ported under the Boost licence; parsing: Yo's own) |
| the executor and tasks | Yo | `std/async/executor` (EX-3) |
| the panic record, the checks' glue, `yo_start` | C, in the runtime's unit, with no libc (F1) | Yo's runtime templates |
| `memcpy`, `memmove`, `memset`, `memcmp` | wasm: instructions (M). Elsewhere: a few lines of C in the runtime's unit | Yo's; compiler-rt has none |
| libm | C | on a target with no C library: the vendored musl subset (P8), MIT, with its notice. On a hosted target: the platform's |
| 64-bit and 128-bit arithmetic, soft floats, `__aeabi_*` | C and assembly | **LLVM's compiler-rt builtins**, built for each floor triple in the toolchain |
| instruction selection, the linker | | LLVM: clang and lld in `yo-cc` |

## 3. The targets

| Triple | Promise | Tested by | Needs first |
| --- | --- | --- | --- |
| `wasm32-unknown-unknown` | **first**, at W4b | node, in CI | nothing new in the toolchain: the wasip1 builtins link when named by path (M) |
| `aarch64-unknown-none` | second, at F5 | `qemu-system-aarch64 -M virt`: a UART at a fixed address, exit by semihosting | builtins in the toolchain; the driver links with `ld.lld` itself (M: clang's driver starts `gcc` for some bare triples) |
| `thumbv7em-none-eabihf` | third, at F6 | `qemu-system-arm -M mps2-an386` (Cortex-M4) | LLVM's ARM target and builtins in the toolchain (M: `yo-cc` has X86, AArch64 and WebAssembly only) |
| `riscv32imac-unknown-none-elf` | third, at F6 | `qemu-system-riscv32 -M virt` | LLVM's RISC-V target and builtins |
| `x86_64-unknown-none` | **not promised** | it links (M) but needs a boot protocol to run at all | a user |
| `x86_64-unknown-linux-none`, `aarch64-unknown-linux-none` | at LN1 | natively, on the x64 and arm64 Linux runners | nothing in the toolchain: its builtins for the two Linux triples are there |

`src/target.yo` gains `Os.None` (cfg name `none`, the one name of every floor target, wasm included), the arches
`thumbv7em` and `riscv32imac`, and the env words `eabihf` and `elf`.

A `-linux-none` triple has the OS `linux` and the env word `none`, beside `gnu` and `musl`. It is a floor target
by that word: "does this target have a C library" is one function over the triple, and the seam, the refusal
and the link line ask it. What such a program has beyond the floor comes in stages:

| Stage | A program has | When |
| --- | --- | --- |
| LN1 | the floor's std, `LinuxConsole`, `LinuxHeap`, arguments and environment, `exit`, random bytes, a clock by system call. One thread. No `Io` unless the root declares one | scheduled |
| LN2 | files, sockets, timers, processes and tasks: the native `Io` (the io_uring loop), with no declaration. The clock through the vDSO. Local time is UTC | on a named program that needs them |
| LN3 | threads, the parallelism runtime, thread-local storage | on a named program that needs threads |

Thread-local storage, the executor, the system-call layer and threads are **not** part of the shared seam: the
bare targets have one thread and take their loop from `global_io`, and forcing one abstraction over both would
serve one user (VERDICTS-141 part 1).

**What the next toolchain build carries**, whenever it is made for its own reasons
([`BUNDLED_TOOLCHAIN`](BUNDLED_TOOLCHAIN.md) §5.6): compiler-rt's builtins for `wasm32-unknown-unknown`,
`aarch64-unknown-none`, `x86_64-unknown-none`, `thumbv7em-none-eabihf` and `riscv32imac-unknown-none-elf`, and
LLVM's ARM and RISC-V targets in `yo-cc`. No libc for any of them.

**What a small machine changes.**

| Fact | Consequence |
| --- | --- |
| `usize` is 32 bits | already true on wasm32, and the Tier 1 rule already sends size and bit math there |
| one thread | no `std/thread`, no parallelism runtime, no thread-local storage. The runtime's own atomics are plain loads and stores under the single-thread define of F1 |
| `Rc` | works: its counts are not atomic |
| `Arc` and `Atomic*` | work where the CPU has compare-and-swap. All four promised triples have it for 32 bits. A 64-bit atomic on a 32-bit CPU is a library call nobody provides: refused by §4. A triple with no compare-and-swap (`thumbv6m`, `riscv32imc`) is not promised; there `Arc` would be refused the same way |
| no FPU, or single precision only | `f64` is compiler-rt's soft float. Nothing changes in the language; it costs speed and flash. `thumbv7em-none-eabihf` has `f32` in hardware, `riscv32imac` has none |
| async | tasks are state machines, so no stack switching is needed anywhere. They need an executor: `global_io` |
| an interrupt handler | to the type system it is another thread: what it shares with `main` must be `Sync`. Not in the first version; see §5 |

## 4. Which std exists, and how a missing part is refused

- Everything that needs the OS ends in a leaf that the source already declares: a `c_include` or `extern("c")`
  symbol, or a runtime entry (`extern("Yo", …)`).
- The compiler has a table: for each target, which leaves have a provider, and for each leaf that has none, the
  name of what is missing (`files`, `console`, `clock`, `random`, `threads`, `process`, `sockets`, `atomics64`,
  `c library`).
- The reachability pass that `check`, `compile` and `build` run walks the program from its roots. A reached leaf
  with no provider is **one coded diagnostic**: the std function through which the program reached it, the
  capability, the target, and one chain of calls from the root.
- **The list of std modules for each target is generated** from the same table and compared in `tree-hygiene`
  (`scripts/check-std-targets.sh` is where it goes). The manual and `yo context` print it. Nobody writes it by
  hand.

The same pass serves the hosted targets: `std/thread` on `wasm32-wasip1` becomes this diagnostic and stops
being a link error.

| | How | Cost for Yo |
| --- | --- | --- |
| Rust | three crates: `core`, `alloc`, `std` | every import in every program would be renamed, for users who never leave a hosted target; and the split did not stop `wasm32-unknown-unknown`'s std from failing at run time |
| Zig | one std; a compile error from inside std when a missing thing is analysed | it rests on lazy analysis. Yo checks a module's definitions eagerly, and the error would point into std |
| **Yo** | one std; the declared leaves are the truth; the refusal is at the program's reach | one pass and one table |

**Rejected:** a pragma on each std module that says what it needs. It is a second statement of what the leaves
already say, and the two would drift. `println` and formatting live in one module, so a module is the wrong unit.

**The fallback.** If the pass cannot name the std function well (a leaf reached through a `Dyn` value has no
single chain), the generated table is checked at the import instead, which is coarser and always possible.

## 5. The language side

| Need | Decision |
| --- | --- |
| Heap | `global_allocator`, required on a floor target (§2) |
| Entry | `yo_start` (§2). The build step's `entry` field names the ELF entry symbol when the linker script does not |
| Panic | the record and a trap (§2) |
| Volatile and MMIO | `ptr.read_volatile()` and `ptr.write_volatile(v)` (FS-D4): `*(volatile T*)p` in C, `load volatile` and `store volatile` in IR. `black_box` is then written over them and works on wasm (`issues/questions/no-volatile-so-black-box-needs-inline-asm.md`) |
| Interrupts | a handler is an `export`ed function. The vector table and any entry stub are `global_asm`, which exists. No attribute in the first version. Sharing state with a handler safely is a later ruling, when F6 has a program that needs it |
| Inline asm | exists for x86_64 and aarch64. F6 adds the register classes of thumb and RISC-V. wasm has none |
| Linker scripts and sections | a `linker_script : "./board.ld"` field on `build.executable` (a new build builtin, so the seed rule of `AGENTS.md` applies). Sections are set in `global_asm`. A section attribute on a Yo static is not in the first version |
| Async | `global_io` and the program's executor. std ships `JsLoop` for the browser; a board's loop is a package's |
| Board support | not Yo's. No vendor header, no register description and no startup file is shipped: those are packages, each with its own licence |

## 6. NO_LIBC_BY_DEFAULT

[`VERDICTS-141`](../verdicts/VERDICTS-141-no-libc-is-a-target-not-the-default.md) ruled on the whole of that plan. Its head has the verdict on each phase and decision.

| NO_LIBC phase | Becomes |
| --- | --- |
| P0's header gating, the freestanding `mem*`, the compiler-rt audit | **floor**, F1 |
| P2: the panic sink, the owned console writer | **floor**, F1 |
| P3: formatting and parsing | **floor**, F2 |
| P8: libm | **floor**, F2, linked only where the target has no C library |
| P0's system-call wrappers, the start-up half of P0b | **LN1**: the two Linux floor targets |
| P4, P4b; P7 if a program resolves names | **LN2**, on its trigger |
| P5, P6, the TLS half of P0b | **LN3**, on its trigger |
| P1 (mimalloc without libc), P9 (the default flips), P10 (Windows without the CRT), the `--libc` flag | **void** |
| nothing of the old plan | **M1**: static musl, the self-contained build, gets Yo's own `mem*` |

## 7. Proofs

- **Proving does not change.** The kernel and the report run in the compiler, on the host.
- **A proof is for one target.** The verifier takes the pointer width from the target (R). A function proved for
  64 bits is not proved for 32. So `--report` for a floor program is run with its `--target`.
- **Erasure does nothing on 32 bits today** (R: `record_elidable_guard_sites` in `src/verifier/driver.yo` returns
  0 unless the pointer width is 64, "until the wasm32 twin case is validated"). On a microcontroller, erased
  checks are flash and time, so this is where erasure pays most. FP lifts the rule by that twin run. It can use the
  wasip1 leg now and waits for nothing in this plan.
- **A failed check needs a sink.** On the floor it is the panic record and a trap. The loader, a debugger or
  semihosting reads the record.
- **Each check's message is bytes in flash.** A proved and erased check takes its message with it. Dropping the
  messages of the checks that stay is a size option left out until a size budget test exists
  ([`FIXED_REGION_ALLOCATOR`](../reference/FIXED_REGION_ALLOCATOR.md) §6 item 7); the gates below record the
  size so that there is a number to start from.

## 8. Phases

**This is the one table of this plan and of [`NO_LIBC_BY_DEFAULT`](NO_LIBC_BY_DEFAULT.md)** (VERDICTS-141). Every
gate is one commit with every listed check green. Sizes are judgment. A release is a target; a phase lands in
the first release that has it. Proof work and compile time come first on the roadmap, and nothing here holds
v0.3.0. The wasm phases (W0, W4a, WL, W4b) are in [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md)'s third
amendment.

| Id | What | Needs | Gate | Size | Release |
| --- | --- | --- | --- | --- | --- |
| **M1** | static musl made fast: Yo's own `memcpy`, `memmove` and `memcmp` (`scripts/musl-fastmem.c`, compiled with `-fno-builtin`) are linked into every `x86_64-unknown-linux-musl` program, as the release's compiler has them today. The manual says that a static musl program should declare `Mimalloc` | | the allocating benchmark of VERDICTS-141 within 1.5 times the glibc build with the same heap; `nm` shows the runtime's `memcpy`; the musl leg green | S, 1 to 2 days | v0.3.1; may start at once |
| **F1** | the runtime's C unit links no libc when the target has none: gated headers, one panic sink with the record, a single-thread define (NO_LIBC P0's gating and P2) | | the trap corpus prints the same bytes on hosted targets; an internal test compiles the unit with `-ffreestanding -nostdlib` for wasm32 and links a program with no imports | M | v0.3.3; may start at once |
| **F2** | numbers printed and parsed in Yo (P3: Ryu ported under the Boost licence; parsing over `std/big-nat`); the libm subset for the targets with no C library (P8), with its notices | | every finite value of the corpus prints in its shortest form and reads back to the same bits; a differential corpus against libc; the subset within 1 ULP of glibc on a value corpus, with the differences listed; `check-notices.sh` knows the vendored files | M to L, and M | v0.3.3 to v0.3.4; P3 may start at once |
| **F3** | the refusal by reachability; the generated table of std per target; `check-std-targets.sh` reads it | F1 | the table is made and compared in `tree-hygiene`; one CLI case for each capability | M | v0.3.4 |
| **F4** | the heap on the floor: the required declaration, `NoHeap`, the growing TLSF written once over a `PageSource` trait, `WasmHeap` (the `memory.grow` builtin first, by the seed rule) | F1 | the TLSF tests on wasm32; CLI cases | S to M | v0.3.4 |
| **W4b** | `wasm32-unknown-unknown`, the first floor target | WL, F1 to F4 | DIRECT_WASM_BACKEND's | M | v0.3.4 or v0.3.5 |
| **LN1** | `x86_64-unknown-linux-none` and `aarch64-unknown-linux-none`: the system-call wrappers in the runtime's C unit, `_start`, `LinuxConsole`, `LinuxHeap`, arguments and environment, `exit` | F1, F3, F4 | the four programs below run natively on the x64 and the arm64 runner; `file` says static, `nm -u` is empty, the link line has `-nostdlib`; a reached C symbol is the coded refusal (a CLI case); asking for a sanitizer is an error; the stripped hello is no larger than the static musl one, and its size is recorded | M | v0.3.5 |
| **FA** | tasks on the floor: `JsLoop`, tokens, `yo_complete` | GI (EX-3), W4b | a timer, two tasks and a host promise under node; a blocking wait that only the host can end panics | M | after GI |
| **FP** | check erasure on 32 bits: the 64-bit rule lifted | step KE | a twin run of the wasip1 leg, with and without erasure, same output | S to M | with step KE; may start at once |
| **F5** | `aarch64-unknown-none`: `Os.None`, the volatile builtins, `linker_script`, the qemu job | W4b; a toolchain with its builtins | the four programs below on `qemu-system-aarch64` | M to L | the first release after that toolchain |
| **F6** | `thumbv7em-none-eabihf`, `riscv32imac-unknown-none-elf`: the two arches, the `asm` register classes, two qemu jobs | F5; a toolchain with ARM and RISC-V | the four programs below on each | M each | after F5 |
| **LN2** | files, sockets, timers, processes and tasks on `-linux-none` (NO_LIBC P4, P4b; the vDSO clock; P7 if needed) | LN1; **a program that someone means to ship there and that needs them, named in the PR that starts it** | the file, network and process files of the language suite green on `-linux-none` with the output of the glibc build; `strace -c` shows only the expected calls | M to L, twice | none: on its trigger |
| **LN3** | threads on `-linux-none` (NO_LIBC P5, P6, thread-local storage) | LN2; a named program that needs threads | the thread, sync and parallelism files green there; a threaded leak corpus clean | L and M | none: on its trigger |

**What may start at once, beside the proofs and compile time:** M1, F1, P3 of F2, and FP.

**The gate of F5, F6 and LN1.** Four programs: a hello through a `global_console` (the UART on an emulator,
`LinuxConsole` on Linux); a panic, whose record the harness reads; a list that grows in a `Tlsf` region until it
is refused; a task that waits on a timer through a `global_io` the test supplies. On an emulator each ends with
an exit code by semihosting, and on Linux with the process's. The size of each is written to the job's summary.

## 9. Non-goals

- A C library of Yo's own, or a libc for a bare target in the toolchain.
- Linux without a C library as the default of any host, a flag that turns libc off, and Windows without the
  CRT (VERDICTS-141).
- A second io_uring loop written in Yo so that Linux and the bare targets share an executor.
- Board support in std: vendor headers, register descriptions, startup files.
- Threads on a floor target.
- `x86_64-unknown-none`, a triple with no compare-and-swap, and a 16-bit target, until a user needs one.
