# VERDICTS-115 — C0 ends: `heap.Tlsf` is a TLSF heap over a static region the root declares; `heap.Debug` counts and checks, and only the compiler judges a leak (Fable 5.2, 2026-12-12)

Status: the verdict as delivered, on the three questions of the C0 end lane (`v89-c0end`: c0b-2 and c0b-3).

Fact base: `origin/develop` `0ec2648e9`, read in the lane's worktree. **measured** = run in this session with the installed seed `yo 0.2.87`, or where said with the develop build of `6cb0c906f` (`v88-gen3base`, two commits behind the tip, after c0b-1 and A3). **read** = from source. *Judgment* = an assessment. No compiler was built. The probes are in `v115-probes/`.

## Verdict

| Q | Ruling | Confidence |
| --- | --- | --- |
| Q1, where the region lives | **Adopt (b), amended: it needs no compiler feature.** The region is a `::` constant of the root, and the declared value holds `addr_of` of it. It is a static in `.bss` today, on the seed. Reject (a) and (c) | 70% |
| Q2, what `heap.Debug` is | **Adopt (a), with five amendments.** An allocator counts and checks blocks; only the compiler judges a leak. Reject (b) | 80% |
| Q3, how `yo test --allocator debug` reaches the compile | **Adopt (a):** an internal compile flag, valid only with `--test-harness` | 90% |
| Scope | `yo test --allocator` keeps only `debug`: adopt. **Amended:** the cases that read live-at-exit counts declare `Tlsf` in the test file; they do not move to `--allocator debug` | 85% |
| Sequencing | All of it is v0.2.89 and none of it is seed-gated. One compiler bug (finding 1) is fixed first: both `heap.Tlsf` and `heap.Debug` need it | 75% |

## What was measured

| Fact | Result | Label |
| --- | --- | --- |
| A hello-world on this box | `check` 12.7 s, 229 MB. `compile --emit-c --skip-c-compiler` 12.7 s, 290 MB. clang `-O0` on its C: 1.1 s, 113 MB | measured |
| `Array(u8, 4 MiB).comptime_fill(u8(0))` as a `::` constant | compile to C 14.2 s, 441 MB, a 12.8 MB C file. clang `-O0`: 7.7 s, 469 MB | measured |
| The same at 16 MiB | compile to C 15.6 s, 830 MB, a 50.5 MB C file. clang `-O0`: 28.7 s, 1.59 GB | measured |
| So, per MiB of zero-filled region | yo: +0.2 s, +34 MB, +3 MB of C. clang: +1.7 s, +92 MB. The lane's "13 s and 420 MB" for 4 MiB are the totals; 12.7 s and 290 MB of them are any compile | measured |
| `.Some((*u8)(addr_of(_R)))` inside a `::` value | "Expected compile-time value". The same field typed `?*Array(u8, 4096)` and given `addr_of(_R)` uncast: accepted | measured (`q1/cast.yo`, `nocast.yo`) |
| No implicit `*Array(u8, N)` to `*void` | E0601. So a value that holds the region's address carries `N` in its type | measured (`q1/erase2.yo`) |
| `addr_of` of a `::` constant | A non-`const` C static with a constant initializer (`static atomic_size_t __yo_cptr_0 = 0;`). A write through the pointer holds, module init does not re-assign it, and an `atexit` handler read it back | measured (`q1/slot.yo`) |
| A root that owns `_REGION :: Array(u8, 1 MiB).comptime_fill(u8(0))` and declares a heap whose value is `(region : addr_of(_REGION), …)` | Passes E0961, emits `static T __yo_global_allocator = { .region = &__yo_cptr_0, … }`, runs a container workload. `size`: `.bss` 1,048,648; the binary is 58,688 bytes | measured (`q1/static_region.yo`) |
| A constructor `over(generic(N : usize), comptime(region) : *Array(u8, N), comptime(report_at_exit) : bool) -> comptime(Heap(N))` with two `comptime_assert`s | `N` is inferred from the pointer; the value is a constant; a 4096-byte region is a compile error with the constructor's message | measured (`q1/ctor_region.yo`, `ctor_region_small.yo`) |
| A generic impl of `GlobalAlloc` as the declared heap (`impl(generic(B : Type), where(B <: GlobalAlloc), Counting(B), GlobalAlloc(…))`, and the same with `generic(M : usize)`) | `check` passes. The C does not compile: `__yo_ga_alloc`, `__yo_ga_realloc` and `__yo_ga_free` call three functions that are never emitted. Seed 0.2.87 and the develop build. An impl written on the instantiated type (`impl(Counting(SystemAlloc), …)`) compiles and runs | measured (`q2/wrap.yo`, `wrap_concrete_impl.yo`, `q1/sg_a_decl.yo`) |
| In a trait impl generic over a value (`generic(M : usize)`), a method that calls a sibling as `Self.alloc(state, …)` | E0601 in the sibling's body: `M` is a `Type` there. The same file without the sibling call runs. Seed and develop build | measured (`q1/static_region_generic3.yo`, `sg_a.yo`) |
| LeakSanitizer and where a region comes from | A libc block referenced only from inside an `mmap`ed region is reported as leaked. The same block inside a `malloc`ed region held by a static is not | measured (`lsan/region.c`) |
| A test file that declares its own `global_allocator` | Works under `yo test`: "Using the root module's global_allocator". With `YO_TEST_IN_PROCESS=1` the next file, which declares nothing, gets the system heap | measured (`q3/`) |
| The same file under `yo test --allocator debug` | Its assertion that the declared heap's own count returns to its start fails: the tracker's quarantine keeps freed blocks | measured (`q3/declares.test.yo`) |
| The leak verdict's inputs in the C arm | Module globals registered as roots in `__yo_main_module_init` (`src/codegen/functions/generation.yo:1553-1562`, the only caller of `__yo_debug_alloc_root`), the program's thread count (`src/codegen/parallelism/runtime.yo:28-32`), the main-returned mark, `_Exit(23)` | read |
| `TlsfHeap`'s two aborts | `panic(&"TlsfHeap.free: …")` (`std/heap/tlsf.yo:411`, `:416`). `panic` builds a `String` (`std/assert.yo`: `msg.to_string().to_cstr()`) | read |
| `libc.atexit` | Takes `fn() -> unit`: the handler gets no argument | read (`std/libc/stdlib.yo:32`) |
| Who runs std's tests in CI | Stage 1 (`test.yml:1313`), never the seed | read |
| NO_LIBC's use of the fixed arm | "`fixed` remains the embedded choice and needs nothing from libc at all"; the "libc-free `--allocator fixed --debug-heap` oracle is usable from P0" (`plans/backlog/NO_LIBC_BY_DEFAULT.md` D2, D3) | read |

## Q1: the region is a static the root declares

Adopt (b). The lane set it aside for two reasons, and neither holds as stated.

- **"The cast makes the value runtime."** Only the cast does. A field typed `*Array(u8, N)` takes `addr_of(_REGION)` as it is, and E0961 already allows that pointer. The cast to `*u8` happens at run time, in the first call.
- **"It needs a compact comptime zero value, so it is seed-gated."** It needs nothing new. The static form compiles and runs on the seed today, with the region in `.bss`. What a large region costs is compile time and memory, linear in its size (the table above). That is a performance bug with a fix that changes no source, and it gates nothing.

The root reads:

```yo ignore
{ Tlsf } :: import("std/heap/tlsf");
HEAP_BYTES :: (usize(4) * usize(1 << 20));
_HEAP :: Array(u8, HEAP_BYTES).comptime_fill(u8(0));
global_allocator :: Tlsf.over(addr_of(_HEAP), report_at_exit : true);
```

The spelling of the constructor is the lane's. Its shape is the probed one: `N` inferred from the pointer, every parameter `comptime`, the result `comptime(Tlsf(N))`.

Reasons:

- **It is what the allocator is.** `FIXED_REGION_ALLOCATOR.md` §0 and §2.2 chose static storage on purpose: no `malloc`, no `mmap`, no startup call, no failure at first use, and §6 lists it as what lets the allocator compose with a freestanding target. NO_LIBC's P0 counts on it. Options (a) and (c) both turn `heap.Tlsf` into a capped heap inside a hosted process and leave the static form to be built later under another spelling.
- **It is explicit.** The reader of the root sees the region and its size. Option (a) hides a per-target switch (pages, or a C-library block on wasm), which is `heap.PlatformDefault` again at a smaller scale (VERDICTS-113 Q1).
- **Both faces of TLSF then say the same thing.** `TlsfAllocator.new(&mut buf)` is a heap over a buffer the caller lends. `Tlsf.over(addr_of(_HEAP), …)` is a heap over a static the root owns.
- **Option (a) is wrong under the sanitizer `yo test` uses by default.** LeakSanitizer does not scan a mapping the program made itself, so a libc block held only by a Yo object in the region (a `CAllocator` block, a `DIR*`, an OpenSSL object) is a false leak (measured). A static is a root. Option (c) does not have this problem; it is rejected for the first reason only.

Conditions:

1. **Finding 1 is fixed first.** The value carries `N`, so the `GlobalAlloc` impl is generic, and a generic impl as the declared heap does not compile today. `heap.Debug(B)` needs the same fix.
2. **The size is checked at compile time**, in the constructor: at least the control block and a useful block (the old flag's floor was 64 KiB), at most 4 GiB. This replaces the `--heap-size` range check and §7.1's error 5, and `cli.yo`'s 32-bit check goes. A cli-case pins the message. The error should name the declaration; in the probe it names only the `comptime_assert` line.
3. **`TlsfHeap`'s aborts allocate nothing** (finding 3). Under the global face a double free must print its message and abort. Today it would build a `String` through the heap whose lock it holds. `__yo_panic("literal")` is the form the prelude uses. A cli-case: a double free under a `Tlsf` root aborts with the message and does not hang.
4. **The lock is the new part, so it gets a test:** threads that allocate and free across each other under a `Tlsf` root, beside §7.2's container, `Rc`, `dyn` and `io.async` workload.
5. **`report_at_exit` keeps the fixed arm's line** (`heap: peak … of …, N allocations, live at exit: B blocks / M bytes`), and the report is also a method a program can call. The `atexit` handler gets no argument: it finds the heap through a module slot that is `addr_of` of a `::` atomic constant (measured: writable, and module init does not re-assign it). A module-level `:=` variable is the wrong slot, because the first allocation can come before module init runs. On wasm, check that the line appears: the C arm calls its report at the end of `main` there instead of using `atexit`.
6. **The cost is filed**, with the table: a zero-filled comptime array costs 34 B per element in the evaluator and 3 bytes of C per element. Codegen emitting `{0}` for an all-zero array removes the C half (the larger one) and is small enough to ride c0b-2. The evaluator's compact form is its own item. Until then the manual says what a region costs to compile, and the tree's cases use 64 KiB to 1 MiB.
7. **The OOM line loses its parenthesis.** `out of memory: requested N bytes` no longer names the region and its live bytes, because the compiler's wrapper prints it and knows nothing of the heap. Accepted; no hook is added for it.

## Q2: `heap.Debug` counts and checks; the compiler judges

Adopt (a).

The reason is who knows what. A leak verdict needs three facts about the program: which storage is a module global, whether the program's own threads are still running, and whether `main` returned. The heap knows none of them. The compiler knows all three and already feeds them to its C arm. Option (b) would publish them as a trait that codegen calls on an opted-in allocator. That trait would have one implementor, and it would freeze runtime internals as std API: "a thread the program started" is the parallelism runtime's notion today and changes with user-defined executors. *Judgment:* the judge of the compiler's drops is also better kept outside the code the compiler emits from Yo.

Amendments:

1. **Write the rule down**, in the plan and in `heap.Debug`'s module doc: an allocator reports what is live; it never says "leak" and never changes the exit status. Its lines start with `heap:`. The compiler's arm keeps `debug allocator:`, which is what the test runner matches.
2. **The counts are API**, not only a printed line: `live_blocks`, `live_bytes`, `peak_bytes` and `report`, read through `addr_of(global_allocator)`. A program that wants a verdict asserts on the counts around a scope in `main` and exits as it chooses (§7.2's `LiveCount` test is the model). That is the program-level oracle that replaces exit 23.
3. **`report_at_exit : bool`**, the same field as `Tlsf`'s. `heap.Debug` does not print unless asked.
4. **It carries the re-entry guard (§7.1 error 6) if a thread-local `bool` costs no block** (the lane reads the emitted C). `Debug(MyHeap)` is then how a program checks its own `GlobalAlloc`, and `global-allocator-debug-reentry-aborts` becomes a root. If it does cost a block, the guard stays with the test flag and that case becomes a test file under it.
5. **Say how a foreign pointer is detected.** With a header check word, a wild pointer can fault before the message; the compiler's arm avoids that with a table. Either is acceptable in std if the doc says which.

What programs lose: `yo build` and `yo compile` no longer produce exit 23. `build-allocator-debug` becomes a `Debug(System)` root whose two runs print their counts and exit 0. The verdict's own cases stay test cases (`test-allocator-debug-fails-a-leaking-test`), and `global-allocator-debug-reports-a-leak` becomes a test file that declares `LiveCount` and runs under the flag.

## Q3: an internal flag beside `--test-harness`

Adopt (a). The batch is the test file itself, compiled with `--test-harness`, and the harness program is built inside that compile. So the runner must signal the compile under either answer to Q2, and (b) falls with Q2(b).

Conditions:

1. Without `--test-harness` the flag is the ordinary unknown-option error. A cli-case pins that, and `help-compile` has no line for it.
2. The in-process path (`YO_TEST_IN_PROCESS=1`) passes the same argument list. One of the debug cases runs that way.
3. After c0b-3 no string names a heap in codegen: `CodeGenContext.allocator` becomes a flag for the leak check. `allocator-fixed.yo` and the mimalloc arm are deleted, and `emit_heap_format_size` moves to `allocator-debug.yo`.

The user's spelling stays `yo test --allocator debug`, as decided on 2026-10-24. It is not reopened here.

## Scope

- **`yo test --allocator` keeps only `debug`.** Adopt. `fixed`, `mimalloc`, `system`, `--heap-size` and `--debug-heap` leave `yo test`.
- **The count cases do not move to `--allocator debug`.** That flag is a different instrument: it judges, so a test that builds a cycle on purpose fails (`test-debug-heap-sees-an-arc-mutex-cycle` expects "1 passed"); it counts requested bytes, not block bytes; and its quarantine changes what a count means (measured). `a-reference-cycle-leaks-and-the-debug-heap-reports-it`, `test-debug-heap-sees-an-arc-mutex-cycle` and `weak-frees-its-cell-at-the-last-weak` declare `Tlsf` with `report_at_exit : true` in the test file. That works under `yo test` (measured), it is the same allocator, and the goldens keep their numbers. Rename the cases that say "debug heap": the flag is gone, and the words now suggest `heap.Debug`.
- **Windows mimalloc coverage** becomes a root that declares `Mimalloc`, as §7.1 already says.
- **E0964 is retired** with the flags it names, and `global-allocator-with-allocator-fixed` goes.

## Sequencing

Everything lands in v0.2.89. Nothing waits for a seed:

- `heap.Tlsf` and `heap.Debug` use no builtin. The seed only checks them (`yo check ./std`), and check passes on the generic shapes today.
- The fix for finding 1 is in `src/`, so stage 1 has it. Every root that declares these heaps is compiled by a tree binary: the cli-cases, and std's tests, which CI runs on stage 1. The compiler's own roots declare neither.
- c0b-3 was already ruled not seed-gated (VERDICTS-113 Q4).

Order inside the release:

1. Finding 1's fix, with its issue doc and a cli-case (a generic impl as the declared heap compiles and runs).
2. `heap.Tlsf`, with conditions 2 to 5 and its cases.
3. `heap.Debug`.
4. The rest of c0b-3: the fixed arm, `--heap-size`, `--debug-heap`, compile's `--allocator debug` behind the internal flag. The fixed arm leaves in the PR that moves its cases to `Tlsf` roots, not before.

If finding 1's fix does not fit v0.2.89, steps 2 to 4 move to v0.2.90 together. Do not land (a) or (c) to keep the date.

Later, and gating nothing: the evaluator's compact zero array. NO_LIBC inherits a `Tlsf` whose region is already libc-free.

## Plan edits

`plans/backlog/ZIG_STYLE_ALLOCATORS.md`:

- **§7.1, std:** "`heap.Tlsf` is a TLSF heap over a static region the root declares: `_HEAP :: Array(u8, N).comptime_fill(u8(0));` and a value that holds `addr_of(_HEAP)` (VERDICTS-115). Its constructor checks the size at compile time. `report_at_exit` replaces `--debug-heap`."
- **§7.1, errors, item 5:** "the constructor's compile-time check (a region under the minimum or over 4 GiB), on every target."
- **§7.3 C1 and §7.4's first example:** the declaration above replaces `heap.Tlsf(region : (usize(64) * usize(1 << 20)), …)`.
- **§3.5 and §7.4, "`yo test --allocator debug` does not replace the declaration":** add "DECIDED (VERDICTS-115): `heap.Debug(B)` is a tracking wrapper over any `GlobalAlloc`: fill, poison, double-free and foreign-free aborts, live and peak counts, an optional line at exit. It judges nothing. The leak verdict (exit 23) is the compiler's check, reached only through `yo test --allocator debug`; a program asserts on `heap.Debug`'s counts."
- **§7.1, Generation B, c0b-2 and c0b-3:** the order above; "Kept: `yo test --allocator debug`, forwarded to the batch compile as an internal flag valid only with `--test-harness`."
- **§7.2:** add the double free under a `Tlsf` root, the threaded workload, the generic impl as the declared heap, and the region-size error.

`plans/reference/FIXED_REGION_ALLOCATOR.md`: a status line: the allocator is `std/heap/tlsf.yo` since v0.2.89; the region is a static the root declares; `--allocator fixed`, `--heap-size` and `--debug-heap` are read as that declaration and `report_at_exit`.

`plans/backlog/NO_LIBC_BY_DEFAULT.md` D2 and D3: read `--allocator fixed --debug-heap` as a root that declares `Tlsf` with `report_at_exit`. The sentences stay true.

`AGENTS.md`, design decisions: "`heap.Tlsf` (`std/heap/tlsf`) is a TLSF heap over one static region the root declares (`plans/reference/FIXED_REGION_ALLOCATOR.md`)" replaces the `--allocator fixed` bullet; the build block's `--allocator system` goes.

## What would change my mind

- **Q1.** A hosted consumer that needs a region too large to compile as a static before the compact zero array exists. Then a second constructor that takes one C-library block on first use, option (c), is added beside `over`, not in place of it. Or a fix for finding 1 that needs a design change and not a repair.
- **Q2.** A real consumer of a verdict for a program, such as a CI gate over a binary and not a test. The answer is then to give the compiler's check a public flag of its own on `compile` and `build`. The check is the compiler's, so it is not moved into a trait.
- **Q3.** Nothing foreseen.

## Findings

1. **A generic impl of `GlobalAlloc` as the declared heap emits C that does not compile** (S2: a program that checks fails in the C compiler). The entry-point wrappers name the impl's unspecialized methods. Reproducers: `v115-probes/q2/wrap.yo`, `q1/sg_a_decl.yo`. To be filed and fixed first in c0b-2.
2. **A sibling call `Self.method(…)` inside a trait impl generic over a value checks the sibling with the value parameter as a `Type`** (E0601). Reproducer: `v115-probes/q1/static_region_generic3.yo`; `sg_a.yo` is the same file without the call. To be filed. Until it is fixed, `Tlsf(N)`'s methods share code through free functions.
3. **`TlsfHeap`'s double-free and foreign-pointer aborts build a `String`.** Harmless under `TlsfAllocator`; under the global face it is an allocation through the heap whose lock is held (Q1 condition 3).
4. **A zero-filled comptime array is expensive**: 34 B per element in the evaluator, 3 bytes of C per element, and clang `-O0` needs 1.6 GB for 16 MiB. To be filed with the table (Q1 condition 6).
5. **`allocator-debug.yo`'s header says the runtime registers roots too.** Only `__yo_main_module_init` does: `__yo_debug_alloc_root` has one caller. The comment is corrected when c0b-3 touches the file.
6. **Under `yo test --allocator debug`, a declared heap's own live count does not come back down**, because the quarantine holds freed blocks. This is by design; the manual should say so where it shows `LiveCount`.
