# VERDICTS-119 — AFA-9: keep it for the count, not the clock; v0.2.89 can take a two-free-list piece, and "AFA-9 ends" moves (design lane `afa9-verdict`, GLM-5.4 via ZCode, 2026-12-13)

Status: **Adopted by the coordinator on 2026-12-13 as recommended** — Q9-1 (a) all of it, Q9-2 (a) delete the four caller-less entries, Q9-3 (a) a free-listed record, Q9-4 (a) Generation A takes IOCP's three allocations, Q9-5 (b) C one release after B, Q9-6 (a) EX-3's Generation A follows AFA-9's Generation B, Q9-7 (a) a free list counts, Q9-8 (a) 0.3.0 claims allocation-free I/O on the recommended schedule. Schedule: AFA-9a in v0.2.89 (lane `v0289/afa9a`, stacked on `v0289/afa8c`), Generation A in v0.2.90, B in v0.2.91, C in v0.2.92. The maintainer was not asked (standing rule: decide yourself); the adoption is reversible and is reported to the maintainer. Delivered by design lane `afa9-verdict` (GLM-5.4 via ZCode); nothing in the repository was edited by that lane. The plan edits are under "Text to paste". The probes, scripts and logs are the design lane's, under `afa9-eval/`: not in the repository, cited below by file name.

Fact base: `origin/develop` `cf636d473`, read in a detached worktree at that commit with its submodules. **The compiler that measured** is the coordinator's `~/Workspace/Yo-wt/seed-preview/bin/yo` with that tree's `std` (LANE-RULES-0288 §3: a stage 1 of develop `cf636d473` built by the v0.2.87 seed; its mtime is 2026-12-13 08:21, after the commit's 06:40; it prints `yo 0.2.87`; it reports E0948 on VERDICTS-118's `f3` probe, which is the tip commit's own change, #2458, where the v0.2.87 seed reports E0401). **No compiler was built by this lane.** A second compiler, the released `yo 0.2.87` on the same `std`, re-measured part of the main table. Read in full: ALLOCATION_FREE_ASYNC; NO_LIBC_BY_DEFAULT's P0 and P4; LINUX_ASYNC_IO_PERFORMANCE §4; USER_DEFINED_IO_EXECUTORS §15 and §16.8; the IO plan's §3; ROADMAP; POST_VBD_PLAN §4; the emitted C of one probe for four targets; `src/codegen/async/*.yo`. **measured** = run today on this box (WSL2 kernel 6.18.58.1, 32 cores, load 13 to 17 from other lanes' builds; clang 21.1.7 at `-O2`; callgrind, because `perf` cannot count here); **read** = from a plan or the source; **predicted** = follows from read source, not run. *Judgment* marks an assessment.

## The question

Q5 of the plan: "Is 0 mallocs per syscall-bound operation worth ~90 entries on four backends? Decided on AFA-8's numbers; the maintainer leans towards allocation-free, so AFA-9 is the default unless the numbers show no gain." The ROADMAP has "AFA-9 if adopted" in v0.2.88, "AFA-9 ends" in v0.2.89 and "AFA-9 if its numbers do not justify it" out of 0.3. AFA-9 was never started.

## Verdict

| | Ruling | Confidence |
| --- | --- | --- |
| **1. Justified by the numbers?** | **On a count, yes; as a speed-up, no.** Every std I/O call of the cell shape makes exactly one malloc and one free of a 64-byte block, on io_uring and on epoll, from a task, from `main` and from a plain function (**measured**). The block costs 178 instructions per call, 30 to 33% of the user-space instructions of the cheapest calls, and 23 ns by the medians, 0.6 to 1.6% of those calls' time on this box (**measured**). `bench-vs-libuv.sh` will not move. Adopt for the claim and for EX-3, and promise no row | 0.85 |
| **2. The census** | 35 cell entries in a table of 49: **21 never park** on any platform, **5 park on io_uring only**, **9 park on every backend**. **4 have no caller** in `std/`, `src/` or `tests/`, and one of them cannot work on 64-bit. The work is **159 functions** in five runtime files (143 once the four are deleted), 50 `std/sys` call sites and 35 prelude fields. The plan's "~90" is stale. On Windows the cell is not the only allocation per call (**read**) | 0.95 |
| **3. The generations** | A new small piece first: **AFA-9a**, two free lists (the timer node, the park token). Then **Generation A** (runtime and compiler), **B** (prelude and std, on A's seed), **C** (deletion). AFA-8's acceptance counted cells; by AFA-9's yardstick, mallocs, three of its rows read 1 or 2 today (**measured**) | 0.8 |
| **4. The order** | AFA-9 **before NO_LIBC P4** (the roadmap's order, and one body per operation for P4 to seam). AFA-9's **Generation B before EX-3's Generation A**; C need not precede it. After AFA-8 Generation C and before UA-A | 0.8 |
| **5. The releases** | Nothing lands in v0.2.88. **v0.2.89 can take AFA-9a**, and Generation A only if its lane is READY before that cut; B and C cannot: each needs the previous release's seed. So **"AFA-9 ends" moves**: to v0.2.91 at the earliest, to **v0.2.92** on the recommended schedule (A v0.2.90, B v0.2.91, C v0.2.92), with one release of slack before the freeze | 0.8 |

## Facts relied on

| # | Fact | Label |
| --- | --- | --- |
| F1 | A cell-shaped std I/O call costs **1 I/O cell = 1 malloc + 1 free**, per call, on io_uring and on epoll, awaited from a task, from `main` (a frame on the C stack) and from a plain function. Eight operations, 48 rows, all 1.00: a completed cell with no syscall, `setsockopt`, a socket send and a receive that complete inline, a receive that parks, a file write, a file read, open and close, `statx`. The in-place shape started from a plain function is a cell too (2 rows more). The released v0.2.87 compiler on the same `std`, 18 of those rows: identical | measured: `afa9-eval/logs/m1.tsv`, `m1-seed.tsv` |
| F2 | An operation started in place costs **0 cells, 0 mallocs** from a task and from `main`. `yield_now` through its std wrapper is 0 and 0 in all three contexts | measured: `m1.tsv` |
| F3 | The cell asks the heap for **64 bytes**: 50,000 calls, 50,000 requests of 64 bytes; the in-place shape, none | measured: `logs/sizes.txt` |
| F4 | On a fixed-region heap (`--allocator fixed --heap-size 4M --debug-heap`) 50,000 calls make **50,021 allocations** (21 at N = 0); the in-place shape 23; 50,000 socket round trips 100,021. Peak use does not grow (848 B of 4 MiB): a sequential call's cell is returned at once | measured: `logs/fixed.txt` |
| F5 | **Instructions per operation** (callgrind, N = 100,000 minus N = 0): a completed cell 300.0; the same operation in place 122.2. The cell is **178 instructions**. A syscall-bound call: `setsockopt` 533, one socket send or receive 590, `statx` 538, a file write on epoll 617, open or close 1,363.5, a file read or write on io_uring about 1,500 | measured: `logs/instr.tsv` |
| F6 | **Nanoseconds per operation** (median of 9 interleaved runs, pinned to one CPU, load 17): a completed cell 53 on io_uring and 57 on epoll, in place 30 and 34; `setsockopt` 1,477; a socket send or receive 3,491; `statx` 3,748; a file write 21,513 on io_uring and 2,997 on epoll. The cell is **23 ns by the medians**; by the minimums 4 and 16 ns | measured, a rough clock on a loaded box: `logs/nanos.txt` |
| F7 | **The plan's own benchmark, with a malloc column** (`scripts/bench/async-chain.yo`, N = 100,000, run twice with the same result): mallocs per iteration `chain` 0, `select` 0, **`timeout` 1**, `spawn` 0, **`pingpong` 2**, `yield` 0, **`mutex` 2**; I/O cells 0 in every mode; operations in place: `timeout` 2, `pingpong` 2, `mutex` 4 | measured: `logs/chain.tsv` |
| F8 | **Why F7 is not 0**: `__yo_timer_arm` allocates a 32-byte `__yo_timer_t` per timer (`src/codegen/async/runtime-io-linux.yo:1984`, `runtime-io-macos.yo:1084`), freed at expiry or cancel; `__yo_waker_park_new` allocates a 64-byte token per `Park.new(io)` (`runtime-core.yo:838`), which is one per blocked channel send or receive and per contended `Mutex.lock` (`std/async/channel.yo:133`, `:139`, `std/async/mutex.yo:272`). The `-D YO_ASYNC_STATS` counter `io_cells` counts `__yo_io_cell_alloc` only. 300 in-place sleeps in a task: 0 I/O cells, 300 operations in place, mallocs 7 → 308, on both backends. `timeout`: 50,000 blocks of 32 bytes; `pingpong`: 100,000 of 64; `mutex`: 99,999 of 64 | the allocations read; the counts measured: `logs/sl.txt`, `logs/chain-sizes.txt` |
| F9 | `bench-vs-libuv.sh`, unchanged, today (before AFA-9), 7 rounds, pinned, libuv 1.51.0 from the nix store, load 17.21. Ops per second, Yo ring / Yo epoll / libuv: `uecho_1` 210,746 / 205,431 / 171,908; `echo_1` 4,123 / 4,072 / 4,304; `echo_conc` 76,016 / 73,012 / 69,819; `timer` 3,074,085 / 1,111,605 / 1,573,936; `file` 10,795 / 24,547 / 4,736. One op of the echo rows is one send or one receive (`ops` is the rounds × 4) | measured, informational: `logs/bench-vs-libuv.txt` |
| F10 | `IoVTable` has 49 members: 3 executor, 3 in place (`sleep`, `park`, `yield_now`), **35 that return an `IoFuture`**, 8 watch registrations. By runtime, from the emitted C of one probe for `x86_64-unknown-linux-gnu`, `x86_64-apple-darwin`, `x86_64-pc-windows-msvc` and `wasm32-wasip1`: the entry function of every cell label, 35 on each, plus on Linux a second implementation (an epoll or an inline twin) for 19 labels: **159 functions**; and 7 cell constructors | read: `logs/labels-*.txt`, `allocs.py` over `emit/*.c` |
| F11 | The native table's fill is a whitelist. `native_io_entry_c_name` (`src/codegen/async/runtime-core.yo:2142`) maps an in-place field to `__yo_async_<label>_op` for `sleep` and `park`, and to `__yo_async_yield_op` for `yield_now`; any other in-place label is `.None`. Its comment: "the backend operations get theirs in AFA-9" (`:2138`) | read |
| F12 | `scandir`, `opendir`, `readdir` and `closedir` are called by nothing outside the runtime, the prelude's declaration and `std/libc`'s own bindings; every other hit for the four names in the tree is prose or a comment. `opendir` returns a `DIR*` narrowed to `int32_t` (`runtime-io-common.yo:751`), which no 64-bit caller could widen back | read: `git grep` |
| F13 | What a parked operation keeps today. epoll: `__yo_epoll_pending_t` and `__yo_epoll_reg_t`, on per-thread free lists. io_uring: the operation pointer in the SQE and a `__yo_ring_fd_node_t` on a free list. kqueue: `__yo_io_pending_op_t` and `__yo_io_registration_t`, on free lists. IOCP: `__yo_win_overlapped_t`, on a free list. The continuation node (`__yo_async_enqueue_continuation`) is on a free list too. Measured on Linux: a parked receive costs exactly 1 malloc per operation on both backends (F1). **The exceptions, read**: on io_uring `sendto` and `recvfrom` use a **larger cell**, `__yo_dgram_future_t`, which holds the address copy; on IOCP a parked **pipe read** takes a `__yo_win_pipe_read_t` from `__yo_malloc` for each park (`runtime-io-windows.yo:3319`); and on Windows three more allocations sit on the per-call path besides the cell: `__yo_win_utf8_to_wide` (`:260`) takes a block from `__yo_malloc` per path, in `openat`, `statx`, `mkdirat`, `unlinkat`, `renameat`, `symlinkat`, `linkat` and `spawn_cwd`; `__yo_win_fd_mark_socket` (`:1136`) takes a registry node per socket created and per accepted socket, freed at close; `spawn_cwd` builds a command line and an environment block. On wasm nothing parks: every entry is `__yo_wasm_io_completed(r)` | read: the sources and `emit/x86_64-pc-windows-msvc.c` |
| F14 | The cell shape has 50 call sites in `std/sys`, in 7 files (`unix.yo` 10, `dns.yo` 2, `udp.yo` 9, `process.yo` 3, `dir.yo` 6, `tcp.yo` 12, `file.yo` 8), each a one-line `io.async` wrapper. `IoFuture` is in a type position outside `std/sys` only in the prelude's 35 fields. In-tree users of a raw cell or a cell constructor: `tests/sys/socketpair.test.yo` (12 raw table calls bound to locals), `tests/sys/tcp.test.yo` (1), `tests/async/sm-protocol.test.yo` (`io.spawn(io.vtable.*.socket(…))`, and three `IO_future.completed`), `tests/async/future-io.test.yo` (`IO_future.completed`), `tests/async/io-interface.test.yo` (`_counted_openat`), `tests/internal/io-native-runtime.test.yo` and `tests/internal/uring-runtime.test.yo` (assertions on the emitted C), and one sentence in each language's `STD_SYS_MODULE.md` | read: `git grep` |
| F15 | AFA-8's landed sizes, for calibration. Generation A (`771f8ed4d`): 28 files, +821 / −140; under `src/codegen/async/` four files, +396 / −91, of which `runtime-core.yo` alone 392 lines changed (the in-place machinery itself); no Linux, macOS or Windows runtime file. Generation B (`184d4215f`): 27 files, +255 / −126 | read: `git show --stat` |
| F16 | Between the tag `v0.2.87` and `cf636d473` the async runtime differs in two lines added and four removed in `runtime-core.yo` (the `yield` → `yield_now` label) and one line changed in `state-machine.yo`; every `runtime-io-*.yo` is byte-identical | read: `git diff --stat v0.2.87..HEAD -- src/codegen/async/` |
| F17 | The std-level libuv pair, `scripts/bench/async-vs-libuv/bench.yo`, still fails `yo check` on the tree: E0901 at `123:32`, as `issues/2026-12-09-the-vs-libuv-async-bench-does-not-compile-since-errors-as-values.md` says. `pkg-config --exists libuv` fails on this box; the nix store has 1.48.0, 1.51.0, 1.52.1 and 1.53.0 | measured: `logs/bench-check.txt` |

## 1. Is AFA-9 justified by the numbers?

**The baseline the plan's gate names is real and exact.** "Mallocs per std I/O call: 1" holds for every operation I could run, on both Linux backends, however it is awaited (F1). Nothing pools these cells: `__yo_rc_alloc` is `__yo_malloc`, which a default build maps to libc's `malloc`.

**The prize per call is 178 instructions and a few nanoseconds.** In user-space instructions it is large: a third of a `setsockopt` or a `statx`, three tenths of a socket send or receive (F5). In time it is small, because such a call takes 1.4 to 4.1 µs on this box, most of it in the syscall: by the medians 23 ns, 0.6 to 1.6% of the call; by the minimums 4 to 16 ns, 0.1 to 1.3% (F6). This is the plan's own forecast ("syscall-bound I/O will not move") confirmed by measurement. *Judgment:* `uecho_1` of F9, the socketpair echo that isolates the runtime's own cost, takes 4.7 µs per send or receive; the cell is 0.5% of it, inside the script's run-to-run noise. No row of `bench-vs-libuv.sh` should be expected to move (*predicted*; F9 is the baseline to hold the after-run against).

**The count is what the plan buys.** One heap call and one heap return leave the path of every file, socket, directory, process and name-service call. On a fixed-region heap that is 50,021 allocations against 23 for 50,000 calls (F4). And it removes the operation *value*: after AFA-9 an operation exists only inside the frame awaiting it, which is what EX-3's X6 rejects today.

**AFA-8's rows do not read 0 in mallocs (F7, F8).** Its acceptance is "1 cell per operation → 0", and the counter it reads counts `__yo_io_cell_alloc`. The timer node and the park token are allocated through `__yo_rc_alloc` directly, so they are invisible to it. In mallocs, which is how AFA-9's gate is worded: a channel round trip 2, a contended `Mutex.lock` iteration 2, a `timeout` 1. Each is the same malloc and free that F5 prices at 178 instructions, on the plan's headline rows.

**On Windows the cell is not the whole count (F13, read).** A path-taking call there is the cell plus one block per path; a socket, and every accepted connection, is the cell plus a registry node. AFA-9's Generation B as the plan words it would take those calls from 2 to 1, not to 0. Generation A has to take the three Windows allocations too, or the gate has a platform exception.

*Judgment:* by the plan's own rule AFA-9 stays the default, since the numbers do not "show no gain": the mallocs can be brought to 0 (F2) and nothing measured says a bench would regress. What the maintainer should not expect is speed. The two reasons to do it are the claim ("allocation-free async" is true today for yields and joins, and for nothing that touches a file or a socket) and the order (EX-3's operation members are written once).

**Not measured**, and why:

| | Why |
| --- | --- |
| Any number after AFA-9 | AFA-9 is not built. The in-place figures (F2, F5, F6) are of the in-place shape that exists today (AFA-8's `sleep`, `park`, `yield_now` and the join wait), which is the shape AFA-9 gives every backend entry; the after-figures in this verdict are *predicted* from it |
| kqueue, IOCP and wasm mallocs | No macOS, Windows or wasm box. Their entry kinds and allocation sites are read from the source and the emitted C (F10, F13) |
| `bench-vs-libuv.sh` after AFA-9 | Not built. F9 is the baseline, on a box whose load was 17 |
| The std-level libuv rows | The bench does not compile (F17) |
| A contended join wait, and `park` through its std wrapper, as separate rows | Not run. Inside `timeout` (2 operations in place, 1 malloc, 50,000 blocks of 32 bytes) the join wait added nothing |
| What a free list would save in instructions for the I/O cells | Not built |

## 2. The census

**How many.** F10. The plan's "~90 backend entries on four backends" undercounts twice: there are 35 entries, and five runtimes (four backends and wasm), and Linux carries its epoll twins. 159 functions produce a cell today; 143 after the four caller-less entries are deleted.

**Which are already allocation-free after AFA-8.** `yield_now`: 0 cells and 0 mallocs in every context (F2). The join wait on one task: 0 cells, and 0 mallocs inside `timeout`. The table's `park` entry: 0 cells; the token a `Park` is made of costs one malloc (F8). `sleep`: 0 cells and **one malloc** (F8).

**The table.** "Mallocs today" is per call, awaited inside an `io.async` body. On io_uring and epoll it is **measured** (F1) for `read`, `write`, `openat`, `close`, `statx`, `setsockopt`, `send`, `recv`; the other entries and the other runtimes are **read** from the source and the emitted C.

| Entry | Parks on | Mallocs today | What would replace the cell | Risk |
| --- | --- | --- | --- | --- |
| `read`, `write` | epoll, io_uring, kqueue, IOCP | 1. On IOCP a **pipe** read adds 1 per park: `__yo_win_pipe_read_t` | The operation in the frame's `__yo_op` field, as AFA-8's `sleep` is; the backend keeps its pointer and its reference; the pending record stays on its free list | M. IOCP's pipe record must join a free list, or "0 mallocs" has an exception |
| `openat`, `close`, `fsync`, `fdatasync`, `ftruncate` | io_uring only | 1; on Windows `openat` adds 1 per path | The same. On the other three runtimes these are a syscall and a completion | L on the ring: `close` cancels what the fd has in flight first (`__yo_ring_drop_fd`) |
| `accept`, `connect`, `send`, `stream_write`, `recv` | epoll, io_uring, kqueue, IOCP | 1. On IOCP `accept` adds 1: a registry node for the new socket | The same | M. The busiest entries: one cell per message today |
| `sendto`, `recvfrom` | epoll, io_uring, kqueue, IOCP | 1; on io_uring a **larger** cell (`__yo_dgram_future_t`) | The ring needs somewhere to keep the message header and the address copy: a free-listed record, as epoll's `__yo_epoll_pending_t` is | H. A design choice (Q9-3) |
| `statx`, `mkdirat`, `unlinkat`, `renameat`, `symlinkat`, `linkat` | never | 1; on Windows 2, and 3 for the two-path calls | The syscall, then `__yo_io_op_complete(op, r)`. On Windows the path goes into a buffer the thread keeps | Low on Linux and macOS: four lines each. M on Windows (Q9-4) |
| `getdents` | never | 1 (kqueue and IOCP keep per-fd state: once per descriptor) | The syscall, then the completion | Low |
| `socket`, `bind`, `listen`, `shutdown`, `setsockopt`, `getsockopt` | never | 1; on Windows `socket` adds 1: a registry node | The syscall, then the completion. On Windows the registry without a node per socket | Low; M on Windows for the registry |
| `spawn_cwd`, `waitpid`, `getaddrinfo`, `getnameinfo` | never (the call runs inline and blocks the loop) | 1; `spawn_cwd` on Windows also builds its command line and environment block, which are sized per call | The call, then the completion | Low. `spawn_cwd` keeps its variable-size allocations: they are the operation's data, not its cell |
| `scandir`, `opendir`, `readdir`, `closedir` | never | 1 | Nothing: delete them (F12) | None |

The 8 watch entries (`poll_*`, `fs_event_*`) are registrations with a callback, not awaited operations; `poll_init` and `fs_event_init` allocate a handle per watcher. They are not operations and are not in AFA-9.

## 3. The generations

| Piece | Content | Seed gate | Acceptance measurement | Size | Breaks for a user-written `Io` |
| --- | --- | --- | --- | --- | --- |
| **AFA-9a** (new) | Two per-thread free lists: `__yo_timer_arm`'s node and `__yo_waker_park_new`'s token, released at thread exit like the other node pools | None: emitted runtime code only, no compiler change | The malloc column of F7 reads 0 in all seven modes; the `-D YO_ASYNC_STATS` goldens unchanged; the ASan async suites | S. About 40 lines in `runtime-core.yo` and the two timer copies (`runtime-io-linux.yo`, `runtime-io-macos.yo`) | Nothing |
| **Generation A** | Every backend entry gets its in-place body, `(ctx, op : *IoOp, …) -> unit`, on every runtime, Linux's epoll and inline twins included. The cell shape stays as a wrapper: a cell from `__yo_io_cell_new()`, the in-place body run on it, the cell returned. `native_io_entry_c_name`'s in-place arm takes the 31 live labels. The ring's datagram record on a free list. IOCP's three per-call allocations: the pipe-read record on a free list, the wide path in a buffer the thread keeps, the socket registry without a node per socket. Nothing is deleted: the four caller-less entries are left as they are until their fields leave the prelude | None: runtime and compiler only. The seed compiler still fills the table from the cell-shaped prelude | `check ./src`. `tests/internal/io-native-runtime.test.yo`: each backend defines `__yo_async_<label>_op` for every live label. The async suites pass unchanged on every leg, which now run the new bodies through the old shape (*predicted*). On this box the cells and mallocs of F1 are unchanged, by design | L. 143 functions in five runtime files (the 31 live labels' entries and Linux's 19 twins), 16,470 lines of source today. By F15's calibration 1,000 to 1,500 changed lines, more than AFA-8's A. *Judgment:* one lane for 5 to 8 days; three of the five runtimes run only in CI | Nothing: the table still declares the cell shape |
| **Generation B** | The prelude's 31 operation fields take the in-place shape, and its four caller-less fields leave the table (F12). The 50 `std/sys` sites start their operation in place, as `park` does. `completed` is deleted (`complete(op, r)` exists). The `IoFuture` doc comment: the view of an operation an await consumes, and a wait on several tasks. The IO plan's "a cell operation (the cell shape, and every backend operation until AFA-9)" (`IO_INTERFACE_AND_STD_RUNTIME.md:242`). The seven test files of F14 and both docs. The fused-site S3 tagged "for AFA-9" is applied or retired here | **Yes**: the seed must carry Generation A, whose emitted runtime has the in-place entries and whose fill knows the labels | Every row of the F1 table reads 0 cells and 0 mallocs, in a task and from `main`, on both backends (the probe is `afa9-eval/probes/m1.yo`). `bench-vs-libuv.sh` within noise of F9. `std-vs-raw` no worse. New stats goldens | M. By F15's calibration (AFA-8's B: 27 files, +255 / −126 for three wrappers): 35 to 40 files, about +500 / −300. *Judgment:* 3 to 4 lane-days | **Yes.** Below |
| **Generation C** | The cell twins (`__yo_async_<label>_start`), the four caller-less entries' 16 functions, the 7 cell constructors (`__yo_io_cell_new` stays for `__yo_io_op_new()` outside a body and the several-task join wait), the fill's cell arm for those labels, and the two internal tests' assertions on them | The tree's std must no longer call a cell twin (true once B is merged). *Predicted:* stage 1 does not depend on C, because the seed compiler emits its own runtime | The emitted C of one probe has no `__yo_async_<label>_start` for a backend label and no `__yo_io_future_completed`; every suite green | S to M. About −600 lines, 1 to 2 lane-days | Nothing in Yo: after B no Yo code can name a cell entry. Tests that assert on the emitted C change |

**What Generation B breaks for a user-written `Io`** (the in-tree example is `tests/async/io-interface.test.yo`, which runs under `pragma(Pragma.AllowUnsafe)`, the pragma UA-B deletes in v0.2.93):

1. **Every operation member of a hand-built table changes signature.** A table is a struct literal, so the program fails to compile at the table. `_counted_openat` there becomes the shape `_counted_sleep` and `_instant_sleep` have beside it:

   ```yo ignore
   // today
   _counted_openat :: (fn(ctx : ?*void, dirfd : i32, path : *u8, flags : i32, mode : i32) -> IoFuture)({
     c := _counted_of(ctx);
     unsafe(c.*.opens = (c.*.opens + i32(1)));
     IO_future.completed(i32(-2))
   });
   // from Generation B
   _counted_openat :: (fn(ctx : ?*void, op : *IoOp, dirfd : i32, path : *u8, flags : i32, mode : i32) -> unit)({
     c := _counted_of(ctx);
     unsafe(c.*.opens = (c.*.opens + i32(1)));
     IO_future.complete(op, i32(-2))
   });
   ```

   A decorator that copies the native table whole and overrides no operation is unaffected.
2. **An operation is no longer a value.** It cannot be bound to a local, spawned or boxed, and one frame has one operation field, so two operations in flight from one frame no longer compile. `tests/sys/socketpair.test.yo`'s twelve raw calls (`r1 := io.vtable.*.recv(…); r2 := io.vtable.*.recv(…)`), `sm-protocol.test.yo`'s `io.spawn(io.vtable.*.socket(…))` and `tcp.test.yo`'s one call are rewritten: each operation in its own `io.async` body, two in flight as two scoped children. EX-3's X6 (E0971 for a spawned or boxed operation) has nothing left to reject.
3. **A fake `Io`'s "done at once" answer** is `complete(op, r)`, not `completed(r)`.

**What each `std/sys` wrapper becomes.** Today (`std/sys/file.yo:54`):

```yo
read :: (fn(fd : i32, buffer : *u8, size : u32, offset : u64, io : Io) -> Impl(Future(i32)))(
  io.async((e : Io) => e.await(e.vtable.*.read(e.ctx, fd, buffer, size, offset)))
);
```

From Generation B, the shape `park`, `yield_now`, `join_wait` and `sleep` have had since AFA-8 Generation B (a sketch: the two `__yo_io_op_*` names come from `std/sys/externs.yo`, as `future.yo`'s do):

```yo
read :: (fn(fd : i32, buffer : *u8, size : u32, offset : u64, io : Io) -> Impl(Future(i32)))(
  io.async((e : Io) => {
    op := __yo_io_op_new();
    e.vtable.*.read(e.ctx, op, fd, buffer, size, offset);
    e.await(__yo_io_op_future(op))
  })
);
```

After AFA-9 two cells remain in the runtime, neither on a std path inside an `io.async` body: `__yo_io_op_new()`'s, when an operation is started in a plain function (no frame to place it in; the cli-case `raw-extern-future-sync-await-releases` awaits that way, and keeps its cell), and the several-task join wait's (`__yo_join_wait_new` is `__yo_async_park_start()`, `runtime-core.yo:1999`; the IO plan's "where possible" limit). And until AFA-9a two records that are not cells still allocate: the timer node and the park token.

## 4. The order

- **Against NO_LIBC P4: AFA-9 first.** The roadmap already has it so (NO_LIBC is "not started"; P4 is v0.4.0's theme). On the merits too. P4 moves "every libc call site in `runtime_io_common.yo` and `runtime-io-linux.yo`'s non-uring path" to `__yo_os`, which are the same entry functions whose shape AFA-9 changes. Whichever lands second re-reads the Linux entry functions, but AFA-9 first leaves P4 one body per operation: today a read is attempted in the ring dispatcher and again in `__yo_epoll_read_start`, and each copy reads `errno` into its own cell (146 `errno` mentions in `runtime-io-linux.yo`, 52 in `runtime-io-common.yo`). NO_LIBC's P0 (the `__yo_os` seam) is independent and may start any time: it adds `src/codegen/c/os_linux.yo` and gates includes. A request for that plan's lane: write P4's seam-side calls in the in-place bodies, which means after AFA-9's Generation C.
- **Against EX-3's Generation A: AFA-9's Generation B first, and B is enough.** §16.8 says EX-3's A "follows AFA-9's last generation (§15.6: the operation members are written once)". The operation members are final at B, when the prelude flips; C deletes C in the runtime only and changes no prelude or std text. So EX-3's A keeps its target of v0.3.2 on the recommended schedule. If AFA-9 moves out of 0.3, EX-3's A moves one release for every AFA-9 release it waits for.
- **Against AFA-8's Generation C (v0.2.89): AFA-8's C first.** Both delete and extend in the same files and in the same two tests (`io-native-runtime.test.yo`, `uring-runtime.test.yo`). AFA-9a belongs in that lane: it is runtime only, S, and it makes the row AFA-8's C closes read 0 in mallocs as well as in cells.
- **Against UA-A (v0.2.92): AFA-9's B before it.** UA-A's `yo fix --unsafe-wraps` sweeps every call that passes a raw pointer inside `unsafe(...)`, the raw table calls of F14 among them. B deletes most of those calls; the sweep should see their final shape.

## 5. The recommendation

**Can any generation land in v0.2.89?** Only A. B needs a released seed that carries A, and C follows B. So "AFA-9 ends" moves whatever is decided.

| Piece | Earliest by the seed rule | Recommended | Why |
| --- | --- | --- | --- |
| AFA-9a | v0.2.89 | **v0.2.89**, with AFA-8's Generation C | S, runtime only, no gate but its own suites |
| Generation A | v0.2.89 (not v0.2.88: that release is being cut and its lanes are parked) | **v0.2.90**, or v0.2.91 if the lane is not READY by v0.2.90's cut | v0.2.89's row already holds fifteen items. A breaks nothing, so it is safe to land early, and every later generation waits on its release: start the lane now, as a parked `v0289/afa9` lane |
| Generation B | the release after A | **v0.2.91** | Needs A's seed |
| Generation C | with B, or the release after | **v0.2.92**, or with B if B lands early in v0.2.91 | AFA-8 gave its own C one release. *Judgment:* that escape hatch is worth little with no external users; take the release if it has room |
| "AFA-9 ends" | v0.2.91 | **v0.2.92** | One release of slack (v0.2.93) before the freeze at v0.2.94, so 0.3.0 ships with allocation-free I/O and EX-3's A keeps v0.3.2. If A lands in v0.2.91, every row after it moves one release and the slack is gone |

If there is no lane for Generation A before the freeze, the fallback is: AFA-9a alone in v0.2.89 (S), AFA-8 ends the plan for 0.3, the release notes say precisely what is allocation-free, and AFA-9 runs after it: A in v0.3.1, B and C in v0.3.2 or v0.3.3, with EX-3's Generation A moved to the release after B.

**ROADMAP text**, one clause per row, for the recommended schedule:

- v0.2.88: delete `AFA-9 if adopted; `. The decision is this verdict's.
- v0.2.89: replace `AFA-9 ends; ` with `AFA-9a (the timer node and the park token stop allocating: 0 mallocs per channel round trip, `Mutex.lock` and `timeout`; [`VERDICTS-119`](verdicts/VERDICTS-119-afa9.md)); `
- v0.2.90: add `AFA-9 Generation A (every backend operation has an in-place entry on every backend); `
- v0.2.91: add `AFA-9 Generation B (the prelude's operations take `op : *IoOp` and `std/sys` starts every operation in place: 0 mallocs per std I/O call; the four caller-less entries deleted); `
- v0.2.92: add `AFA-9 Generation C (the cell entries deleted): AFA-9 ends; `
- "Out of 0.3": delete `, and AFA-9 if its numbers do not justify it`.

If Generation A lands in v0.2.91, shift B to v0.2.92, C to v0.2.93 and "AFA-9 ends" to v0.2.93.

## 6. Open questions for the maintainer

| | Question | Options | Recommendation |
| --- | --- | --- | --- |
| **Q9-1** | Adopt AFA-9? | (a) All of it, in the four pieces of §3. (b) The 17 live entries that never park only: 4 lines each, no backend state, no risk; `read`, `write` and the socket path keep their cells. (c) Pool the cells instead: a free list in `__yo_io_cell_alloc`, about 10 lines, 0 mallocs in steady state, the cell model kept. (d) AFA-8 ends the plan; AFA-9a only | **(a).** (b) leaves the gate at "0 for 17 entries, 1 for the 14 live entries that park", and those 14 are the busy ones. (c) is what VERDICTS-81 moved away from: a pool take, a reference count, a vtable call and a dispose dispatch per call remain, and it would have to be called "pooled", not "allocation-free". It is the fallback if (a) is refused and the malloc count still matters |
| **Q9-2** | The four caller-less entries | (a) Delete them: the fields in Generation B, the functions in C. (b) Give them in-place twins | **(a).** No caller, 16 fewer functions, and EX-3's `IoOps` four members lighter. (b) writes code nothing can reach |
| **Q9-3** | The ring's `sendto` and `recvfrom`: where the message header and the address copy live | (a) A per-thread free-listed record, as epoll's pending record is. (b) A wider operation field at those two sites. (c) Leave the two as cells | **(a).** One operation-field size everywhere, and the runtime's existing practice for backend records. (c) makes "0 mallocs" untrue for UDP on Linux |
| **Q9-4** | IOCP's allocations besides the cell (F13): the parked pipe read's record, the wide path, the socket registry node | (a) Generation A takes all three: a free list, a buffer the thread keeps, a registry without a node per socket. (b) The pipe record only. (c) None: Windows accepts "the cell removed; a path call and a socket keep one block" | **(a)**, so that the gate has no platform exception. Read from the source, not measured: no Windows box here |
| **Q9-5** | Generation C's release | (a) With B. (b) One release later, as AFA-8's C | **(b)** unless v0.2.91 has room |
| **Q9-6** | EX-3 §16.8's dependency | (a) "follows AFA-9's Generation B". (b) Keep "the last generation" | **(a).** The operation members are final at B |
| **Q9-7** | Is a free list "allocation-free" for the plan's purposes? | (a) Yes for the two runtime records of AFA-9a: bounded by the most operations of that kind in flight at once, as epoll's, kqueue's and IOCP's records already are. (b) No: embed the timer node in the operation and the token in the frame | **(a)** now; (b) is a design item for whoever wants it. A park token cannot live in a frame: a `Waker` hands its pointer to other tasks and other threads |
| **Q9-8** | What 0.3.0 claims | (a) "Allocation-free async": true for I/O only if B lands by v0.2.94. (b) "Executor operations allocate nothing; a file or socket operation takes one 64-byte block" | **(a)** on the recommended schedule, else **(b)**. The sentence must match what the release carries |

**What would change my mind.**

| Toward | Evidence |
| --- | --- |
| Dropping AFA-9 for 0.3 (Q9-1 (d)) | A prototype of Generations A and B moving every `bench-vs-libuv.sh` row by less than its noise on a quiet box (I expect exactly that) **and** the maintainer not needing the claim for 0.3 nor EX-3's A on v0.3.2 |
| Generation A in v0.2.89 | A lane that starts before the v0.2.88 tag and reports READY with `native.yml` green on its own head before v0.2.89's cut |
| (b), the never-parking entries first | `native.yml` unavailable or red for unrelated reasons through v0.2.90: the 14 parking entries are the ones only those legs can run |
| (c), pooling | A measurement that a free list recovers most of the 178 instructions. Not measured here |
| B and C in one release | v0.2.91's row lighter than it looks today |

## Text to paste

**ALLOCATION_FREE_ASYNC.md, the status line, appended:** "AFA-9 was decided on 2026-12-13 by VERDICTS-119: kept, for the count and not the clock (one 64-byte malloc per std I/O call measured on io_uring and epoll; 178 instructions, about 1% of a call's time). AFA-9a (the timer node and the park token stop allocating) lands in v0.2.89; Generation A in v0.2.90, B in v0.2.91, C in v0.2.92."

**§5's stage table, the AFA-9 row replaced by four:**

| PR | Release | Seed | Content | Acceptance |
| --- | --- | --- | --- | --- |
| **AFA-9a** | v0.2.89 | no | Two per-thread free lists: the timer node (`__yo_timer_arm`) and the park token (`__yo_waker_park_new`) | The malloc column of the benchmark table reads 0 in every mode (a counting `malloc` shim; VERDICTS-119 F7). Today: `timeout` 1, `pingpong` 2, `mutex` 2 |
| **AFA-9 A** | v0.2.90 | no | The in-place body of every backend operation on every runtime, the cell shape kept as its wrapper; the fill's in-place arm; the ring's datagram record; IOCP's pipe-read record, wide path and socket registry | `tests/internal/io-native-runtime.test.yo`: every backend defines `__yo_async_<label>_op`. The async suites on every leg |
| **AFA-9 B** | v0.2.91 | A (the seed carries A) | The prelude's 31 operation fields take `op : *IoOp` and its four caller-less fields (`scandir`, `opendir`, `readdir`, `closedir`) are deleted; the 50 `std/sys` sites start their operation in place; `completed` deleted; the seven tests | **Mallocs per std I/O call 1 → 0**, both Linux backends, a task and `main`. `bench-vs-libuv.sh` within noise. `std-vs-raw` no worse |
| **AFA-9 C** | v0.2.92 | none (stage 1 does not depend on it) | The cell twins, the four caller-less entries and the cell constructors deleted | The emitted C has none of them |

**§5's benchmark table**: two rows, and one sentence appended to a third:

| Measure | Baseline | Target | Stage |
| --- | --- | --- | --- |
| mallocs per std I/O call | **1** (measured 2026-12-13, VERDICTS-119 F1: one 64-byte block per call, on io_uring and on epoll, awaited from a task, from `main` and from a plain function) | 0 | AFA-9 B |
| mallocs per executor operation (`sleep`, a blocked channel send or receive, `Mutex.lock`, `timeout`) | **1** (the same measurement, F7 and F8: a 32-byte timer node per `sleep`; a 64-byte park token per blocked channel operation and per contended lock. The cells row above reads 0 because its counter counts `__yo_io_cell_alloc` only) | 0 | AFA-9a |

And, in the row "cells per executor operation", appended to the target cell: "In mallocs the same rows read 2 per channel round trip, 2 per `Mutex.lock` iteration and 1 per `timeout` (VERDICTS-119 F7); AFA-9a takes them to 0."

**§5, a section "AFA-9, measured" after "AFA-8, measured":** the tables of this verdict: F1 and F2 (cells and mallocs per operation), F5 (instructions), F6 (nanoseconds), F7 (the benchmark's malloc column), with F9 as the `bench-vs-libuv.sh` baseline and the command that reproduces it (`LIBUV_CFLAGS` and `LIBUV_LIBS`, since libuv is in no `pkg-config` on the box), and F13's Windows list.

**§7, Q5's "Adopted" cell replaced:** "Decided 2026-12-13 by VERDICTS-119. The census is 35 entries (21 that never park, 5 that park on io_uring only, 9 on every backend; 4 with no caller, deleted), 159 functions on five runtimes. Measured: one 64-byte malloc per call today; 178 instructions, 0.6 to 1.6% of a call's time on the box; no `bench-vs-libuv.sh` row expected to move. Adopted for the claim and for EX-3: AFA-9a in v0.2.89, Generation A in v0.2.90, B in v0.2.91, C in v0.2.92."

**ROADMAP:** the six edits of §5. **POST_VBD_PLAN.md §4:** line 316 loses `AFA-9 if adopted; `, line 317's `AFA-9 ends; ` becomes AFA-9a's clause, its v0.2.90 to v0.2.92 rows gain the three generations, and line 338 loses `, and AFA-9 if its numbers do not justify it`. **USER_DEFINED_IO_EXECUTORS.md §16.8:** "If AFA-9 is adopted, EX-3's Generation A follows AFA-9's last generation (§15.6: the operation members are written once)" becomes "EX-3's Generation A follows AFA-9's Generation B (VERDICTS-119): the operation members are written once, and Generation C deletes C in the runtime only". Its §16.3 X6 keeps its text: after AFA-9's B there is no operation value to reject.

## Found while probing

To file; none is filed by this verdict. Sources are in the design lane's `afa9-eval/probes/`, not in the repository. (Lane `v0289/afa9a`, 2026-12-13: 1 and 2 are filed and fixed by AFA-9a, `issues/fixed/2026-12-13-an-in-place-sleep-allocates-a-timer-node-per-call.md` and `issues/fixed/2026-12-13-a-blocked-channel-operation-and-a-contended-mutex-lock-allocate-a-park-token.md`; the timer entry of the IOCP and wasm runtimes is the same finding, `issues/2026-12-13-a-sleep-allocates-its-timer-entry-on-iocp-and-wasm.md`.)

1. **S3, AFA-8: the in-place `sleep` allocates one timer node per call.** `__yo_timer_arm` calls `__yo_rc_alloc(sizeof(__yo_timer_t))` (`runtime-io-linux.yo:1984`, `runtime-io-macos.yo:1084`) and the node is freed at expiry or cancel. 300 sleeps in a task: `io_cells=0`, `ops_in_place=300`, mallocs 7 → 308, on both backends. Reproducer `sl.yo`; log `logs/sl.txt`. The plan's row is true in cells and reads 1 in mallocs.
2. **S3, AFA-8: every blocked channel operation and every contended `Mutex.lock` allocates one 64-byte park token.** `Park.new(io)` → `__yo_waker_park_new` → `__yo_rc_alloc` (`runtime-core.yo:838`; callers `std/async/channel.yo:133`, `:139`, `std/async/mutex.yo:272`). Reproducer: `scripts/bench/async-chain.yo`, modes `pingpong` and `mutex`, under a counting `malloc` shim: 2 mallocs per iteration each, 0 cells. Log `logs/chain.tsv`. One fix with 1: two free lists (AFA-9a).
3. **S3: four `IoVTable` entries have no caller**, and `opendir` returns a `DIR*` narrowed to `int32_t` (`runtime-io-common.yo:751`), which cannot be widened on a 64-bit target. `git grep -E '\b(scandir|opendir|readdir|closedir)\b' -- std src tests scripts docs` finds the prelude's declaration, the fill's whitelist, the runtime and prose. They sit in a table that EX-3's `IoOps` would carry as four members.
4. **For the AFA-9 lane, not a bug: on Windows three allocations sit on the per-call path besides the cell** (F13): a block per path (`__yo_win_utf8_to_wide`, `runtime-io-windows.yo:260`), a registry node per socket and per accepted socket (`__yo_win_fd_mark_socket`, `:1136`), a `__yo_win_pipe_read_t` per parked pipe read (`:3319`). The plan's "mallocs per std I/O call: 1" is a Linux and macOS figure; on Windows a path-taking call is 2 today. Read, not measured.
5. **S3: a destructuring import bound with `:=` is accepted and emits an undeclared C identifier.** `{ AF_UNIX } := import("std/sys/socket");` then `println(`${AF_UNIX}`)` in `main`: the evaluator passes and the C compile fails with `error: use of undeclared identifier '__yo_v_AF_UNIX'`. On the tree compiler (`logs/repro-r17.txt`) and on the released v0.2.87 seed with its bundled std (`logs/repro-r17-seed-bundled-std.txt`), both run today. The same file with `::` compiles (control, `logs/repro-r19.txt`). `{ O_RDWR } := import("std/sys/constants")` compiles too (`logs/repro-r21.txt`), so I did not find the rule for when the `:=` form works; the plain form is rejected with `Expected "::" instead of ":=" for compile-time known value assignment:`, and the destructuring form should get the same error. Reproducer `probes/repro/r17.yo`; controls `r19.yo`, `r21.yo`. Nothing in the tree uses the form.
6. **Not a bug, for LINUX_ASYNC_IO_PERFORMANCE's table:** on io_uring a regular-file read or write costs a loop round trip, about 1,500 user-space instructions per call, against 617 for the write on epoll (measured, F5), and 21.5 µs against 3.0 µs on this box (F6). It is the documented behaviour (§2: reads stay on the ring; a write whose `RWF_NOWAIT` is refused punts). A row to re-measure on kernel 6.18.
7. **For the AFA-8 Generation C lane:** the several-task join wait still starts a cell: `__yo_join_wait_new` returns `__yo_async_park_start()` (`runtime-core.yo:1999`), and that is the only caller of `__yo_async_park_start` left besides the table. Deleting the cell entry of `park` has to keep that cell park under a private name. Read, not run.
8. **For the AFA-9 lane:** `scripts/bench-vs-libuv.sh` needs `LIBUV_CFLAGS` and `LIBUV_LIBS` on this box. `afa9-eval/logs/uvbench.sh` has a working pair (the store's libuv 1.51.0, built against the glibc the nix shell links). The std-level pair does not compile (F17, an open issue).

## Probes

The design lane's `afa9-eval/`, not in the repository: sources, scripts, logs and the four emitted C files. An index is its `NOTES.txt`. Binaries removed.

| Files | Shape | Result |
| --- | --- | --- |
| `probes/m1.yo` | Eight cell-shaped operations, an in-place one and `yield_now`, each awaited from a task, from `main` and from a plain function, N = 0 and N = 100,000, both backends | `logs/m1.tsv`: 60 rows. `logs/m1-seed.tsv`: 18 rows on the v0.2.87 compiler. `logs/instr.tsv`: 19 callgrind rows. `logs/nanos.txt`: 12 rows |
| `probes/afa9-mallocs.c`, `afa9-sizes.c` | An `LD_PRELOAD` shim that counts heap calls, and one that histograms their sizes | `logs/sizes.txt` |
| `scripts/bench/async-chain.yo`, unmodified, under the shim | The plan's benchmark, N = 100,000, twice | `logs/chain.tsv`, `logs/chain-sizes.txt` |
| `probes/sl.yo` | 300 one-millisecond sleeps in a task | `logs/sl.txt` |
| `m1` on `--allocator fixed --heap-size 4M --debug-heap` | The same operations on a fixed-region heap | `logs/fixed.txt` |
| `probes/p1.yo` | The smallest async program, `--emit-c-to` for four targets | `emit/*.c`; `labels.py` and `allocs.py` over them: `logs/labels-*.txt` |
| `scripts/bench-vs-libuv.sh`, unmodified | The plan's gate | `logs/bench-vs-libuv.txt` |
| `probes/repro/r1`–`r21` | The `:=` import: `r17` the reproducer, `r19` and `r21` the controls | finding 5; `logs/repro-r17.txt`, `repro-r17-seed-bundled-std.txt`, `repro-r19.txt`, `repro-r21.txt` |
| `fable/v118-probes/f2`, `f3` (VERDICTS-118's, read only) | Which compiler the preview binary is | `logs/identity-*.txt` |

Two runs of mine hung and were killed by PID: a probe that read from the wrong end of a socketpair, and a debug line that issued one more receive with nothing to wake it. Both were the probe's.

## Maintainer summary

AFA-9 is worth keeping, but not for speed. I measured what one std I/O call allocates today: exactly one malloc and one free of a 64-byte block, on both Linux backends, however the call is awaited. That block costs 178 instructions, which sounds like a lot and is about a third of the instructions of the cheapest calls, but in time it is about 23 nanoseconds against 1.4 to 4.1 microseconds for the call, most of it the syscall, so under 2%. The libuv benchmark will not move. What AFA-9 buys is a count and a claim: no heap call on any I/O path, and an operation that is no longer a value, which is what the user-defined-executor plan needs.

The work is larger than the plan says: 35 entries and 159 functions across five runtime files, plus 50 places in std. Four of the entries have no caller at all and one of them could never have worked on 64-bit; delete them. On Windows the cell is not the only allocation per call: a path costs one block more and every socket one node more, so the Windows side needs three small designs of its own or the "0" has an exception there.

The useful surprise is elsewhere. Applying AFA-9's yardstick, mallocs, to AFA-8's finished rows shows they are not at zero. A timer still allocates its heap node on every sleep, and every blocked channel operation or contended lock allocates a park token, so the plan's own benchmark does two mallocs per channel round trip. Two free lists, a few dozen lines, fix that. That is what fits in v0.2.89.

The rest cannot end there. Each generation needs the previous release's compiler, so the earliest finish is v0.2.91, and I recommend v0.2.92: the runtime work in v0.2.90, std in v0.2.91, the deletions in v0.2.92, with one release to spare before the freeze. The decisions that are yours: whether to take all of it or only the easy entries; what to do with two datagram operations on io_uring and three Windows allocations that sit outside the cell; and what exactly 0.3.0 should claim.
