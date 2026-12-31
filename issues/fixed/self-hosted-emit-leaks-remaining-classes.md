# Self-hosted-emit leak debt: 50 corpus files fail LeakSanitizer (post sync-await fix)

**Severity:** S1 — self-hosted-emitted binaries leak on 50 corpus files — unbounded in long-running programs

**Status:** FIXED 2026-12-02 (lane v83-leaks, branch `v0283/leak-remeasure`).
The Linux LeakSanitizer re-measure this doc asked for finds one leaking file of
the 50, and that file's two leaks are fixed on the branch. The leak debt that
remains is tracked by its own docs, none of them S1 (see "What is still open").

## Re-measure 2026-12-02 (Linux x86_64, WSL2)

Develop `99011e747`'s stage 1 (built by another lane; develop then moved only
by code that does not touch std/net or the runtime), clang 21, each file run
alone with the runner's default leak verdict (`YO_TEST_LEAK_VERDICT` unset),
`--allocator system`, symbolized:

```bash
yo test ./tests/<file> --std-path ./std --c-compiler clang --allocator system -v
```

A deliberately leaking test (`leak-verdict.yml`'s vacuity probe) failed with
`Memory leak detected:` under the same settings first, so a clean verdict is
not vacuous.

**The 50 files:** 8 no longer exist (the seven `imm_*` files went with
`std/imm`, `gc_cleanup_exit` with the cycle collector). Of the 42 measured, 41
are leak-clean; `tests/net/tcp.test.yo` fails one test.

| File (2026-08-14 name → today) | Tests | LeakSanitizer |
| --- | --- | --- |
| `tests/algebraic_effects.test.yo` → `tests/algebraic-effects.test.yo` | 89 passed | clean |
| `tests/arc.test.yo` → `tests/arc.test.yo` | 36 passed | clean |
| `tests/async_await.test.yo` → `tests/async-await.test.yo` | 295 passed | clean |
| `tests/bootstrap_verification.test.yo` → `tests/bootstrap-verification.test.yo` | 12 passed | clean |
| `tests/cli/arg_parser.test.yo` → `tests/cli/arg-parser.test.yo` | 15 passed | clean |
| `tests/closure.test.yo` → `tests/closure.test.yo` | 48 passed | clean |
| `tests/closure_capture_rc_leak.test.yo` → `tests/closure-capture-rc-leak.test.yo` | 7 passed | clean |
| `tests/closure_param_forwarding.test.yo` → `tests/closure-param-forwarding.test.yo` | 6 passed | clean |
| `tests/collection_literals.test.yo` → `tests/collection-constructors.test.yo` | 16 passed | clean |
| `tests/collections/hash_map.test.yo` → `tests/collections/hash-map.test.yo` | 102 passed | clean |
| `tests/derive.test.yo` → `tests/derive.test.yo` | 71 passed | clean |
| `tests/dyn.test.yo` → `tests/dyn.test.yo` | 74 passed | clean |
| `tests/encoding/base64.test.yo` → `tests/encoding/base64.test.yo` | 21 passed | clean |
| `tests/encoding/hex.test.yo` → `tests/encoding/hex.test.yo` | 10 passed | clean |
| `tests/error.test.yo` → `tests/error.test.yo` | 16 passed | clean |
| `tests/fn.test.yo` → `tests/fn.test.yo` | 28 passed | clean |
| `tests/fs/dir.test.yo` → `tests/fs/dir.test.yo` | 18 passed | clean |
| `tests/fs/file.test.yo` → `tests/fs/file.test.yo` | 30 passed | clean |
| `tests/fs/fs_convenience.test.yo` → `tests/fs/fs-convenience.test.yo` | 16 passed | clean |
| `tests/fs/metadata.test.yo` → `tests/fs/metadata.test.yo` | 10 passed | clean |
| `tests/fs/temp.test.yo` → `tests/fs/temp.test.yo` | 10 passed | clean |
| `tests/fs/walker.test.yo` → `tests/fs/walker.test.yo` | 8 passed | clean |
| `tests/gc_cleanup_exit.test.yo` | deleted with the cycle collector (#1763) | — |
| `tests/http/http.test.yo` → `tests/http/http.test.yo` | 55 passed | clean |
| `tests/imm_map.test.yo` | deleted with `std/imm` (#1289) | — |
| `tests/imm_set.test.yo` | deleted with `std/imm` (#1289) | — |
| `tests/imm_sorted_map.test.yo` | deleted with `std/imm` (#1289) | — |
| `tests/imm_sorted_set.test.yo` | deleted with `std/imm` (#1289) | — |
| `tests/imm_string.test.yo` | deleted with `std/imm` (#1289) | — |
| `tests/imm_threading.test.yo` | deleted with `std/imm` (#1289) | — |
| `tests/imm_vec.test.yo` | deleted with `std/imm` (#1289) | — |
| `tests/impl.test.yo` → `tests/impl.test.yo` | 20 passed | clean |
| `tests/iterator_combinators.test.yo` → `tests/iterator-combinators.test.yo` | 72 passed | clean |
| `tests/net/addr.test.yo` → `tests/net/addr.test.yo` | 36 passed | clean |
| `tests/net/dns.test.yo` → `tests/net/dns.test.yo` | 5 passed | clean |
| `tests/net/tcp.test.yo` → `tests/net/tcp.test.yo` | 24 passed 1 failed | **1 leaking** (fixed here, below) |
| `tests/net/udp.test.yo` → `tests/net/udp.test.yo` | 11 passed | clean |
| `tests/option_result_combinators.test.yo` → `tests/option-result-combinators.test.yo` | 71 passed | clean |
| `tests/process/command.test.yo` → `tests/process/command.test.yo` | 19 passed | clean |
| `tests/rc.test.yo` → `tests/rc.test.yo` | 168 passed | clean |
| `tests/ref_field_borrow.test.yo` → `tests/ref-field-borrow.test.yo` | 22 passed | clean |
| `tests/regex/regex.test.yo` → `tests/regex/regex.test.yo` | 186 passed | clean |
| `tests/sync/atomic.test.yo` → `tests/sync/atomic.test.yo` | 71 passed | clean |
| `tests/sync/channel.test.yo` → `tests/sync/channel.test.yo` | 43 passed | clean |
| `tests/sync/once.test.yo` → `tests/sync/once.test.yo` | 21 passed | clean |
| `tests/sync/rwlock.test.yo` → `tests/sync/rwlock.test.yo` | 22 passed | clean |
| `tests/sync/waitgroup.test.yo` → `tests/sync/waitgroup.test.yo` | 14 passed | clean |
| `tests/sys/bufio.test.yo` → `tests/io/bufio.test.yo` | 14 passed | clean |
| `tests/sys/timer.test.yo` → `tests/sys/timer.test.yo` | 7 passed | clean |
| `tests/encoding/toml.test.yo` → `tests/encoding/toml.test.yo` | 37 passed | clean |

**`tests/net/tcp.test.yo`'s leak** ("connecting to a non-routable address
does not park the event loop", 64 + 16 bytes) was two bugs, both fixed on the
branch:

- `issues/fixed/2026-12-02-an-aborted-tcp-connect-leaks-its-socket-and-its-address-buffer.md`
  (S1): every task aborted while its `TcpStream.connect` is pending leaked the
  socket's descriptor and the address buffer, so `timeout(TcpStream.connect(...))`
  against an unanswering host lost one descriptor per attempt. The connect
  body now owns both across its await.
- `issues/fixed/2026-10-17-the-non-routable-connect-test-leaks-its-pending-task-at-exit-where-test-net-stays-pending.md`:
  the 64 bytes were the io_uring connect future whose cancellation was never
  reaped before the ring was destroyed; the ring's teardown now drops its
  reference.

**The rest of the language suite.** The other 320 files of `tests/`
(everything but `tests/internal` and `tests/cli-cases`) under the same
settings: 318 leak-clean, two failing.
`tests/http/http-limits.test.yo` failed on the same 16-byte address buffer (the
same frames as the tcp test's block: a 1 ms deadline catches the fetch inside
its connect), so it is the aborted-connect bug and is fixed with it
(`issues/fixed/2026-11-14-tests-http-http-limits-with-timeout-fails-the-local-leak-verdict-when-the-deadline-catches-the-fetch-mid-operation.md`).
`tests/net/unix.test.yo` fails "aborting a task whose accept is pending
releases it", which is
`issues/fixed/2026-10-22-an-aborted-accept-leaks-its-peer-address-buffers.md` (S3,
open). In all, 4,845 tests passed in those 320 files and 1,856 in the 42; the three failures are the three leak verdicts above.

**On the branch's stage 1** (`6855dc78a`), same settings: `tests/net/tcp.test.yo`
passes 26/26 on `YO_IO_BACKEND=epoll` and on `uring`; `tests/http/http-limits.test.yo`
passes 6/6 in three runs in a row. Of the other 29 files of `tests/net`,
`tests/http`, `tests/async`, `tests/sys/socketpair.test.yo`,
`tests/spawn-blocking.test.yo` and `tests/cross-thread-wake.test.yo`, 28 are
leak-clean and `tests/net/unix.test.yo` fails its accept row, unchanged
(132 bytes in 2 allocations).

## What is still open

The classes this doc mapped in August (closure captures, awaits inside state
machines, the `own`-param-of-a-generic and block-result classes) no longer
reproduce anywhere in the language suite. What still leaks under a local leak
verdict is filed on its own:

- `issues/fixed/2026-10-22-an-aborted-accept-leaks-its-peer-address-buffers.md` (S3)
  and, until v0.2.80, `issues/fixed/2026-10-24-an-aborted-task-never-drops-its-by-value-captures.md`
  (S2): abort paths, at the time the last language-suite failures.
- `issues/2026-10-18-four-compile-test-cases-fail-the-local-leak-verdict-on-develop.md`
  (S3): the compiler's own in-process compiles in `tests/internal`
  (`compile.test.yo`, the verifier, LSP and watch tests). Re-measured
  2026-12-02 on the branch: the 64-byte `Token` cells (59 KB per compile in
  October) are gone; the "value enum" case leaks 154 bytes of codegen string
  buffers, the PATH-helper case passes (that doc has the trace).

The CI ratchet (`YO_TEST_LEAK_VERDICT: "0"` in `test.yml`, `gates_fast.sh`)
stays until those close: the language-suite legs could drop it once the unix
accept abort is fixed, the `tests/internal` legs only after the in-process
compile leaks are. `leak-verdict.yml`'s allowlist is the leg that runs
verdicts on meanwhile.

## History (the August map, as filed)


**2026-10-18:** a measured in-process sub-case:
`issues/2026-10-18-four-compile-test-cases-fail-the-local-leak-verdict-on-develop.md`
symbolized the four `tests/internal/compile.test.yo` leak-verdict failures —
hundreds of 64-byte `Token` cells per in-process compile through the lexer
chain, unreachable but alive, growing ~59 KB per compile (plus two 40-byte
module-init `String` cells). Resident-compiler relevance: watch mode and the
LSP accumulate per recompile.

**2026-10-14:** the S1 triage isolated one class that is still live and fully general: a block result that is not moved was never released. It is fixed in `issues/fixed/2026-10-14-a-block-result-that-is-not-moved-is-never-released.md`. The 50-file list needs a Linux LSan re-measure before this umbrella can shrink further. The async part is tracked in `issues/fixed/local-leak-verdicts-fail-28-async-tests-ci-cannot-see.md`.

**Status: OPEN — the map for the next RC campaign.** Measured 2026-08-14 on
PR #122 round 3 (Linux, functional ASan), AFTER the sync-await future leak
fix (`issues/fixed/sync-await-future-never-dropped.md`) cleared 29 of the
original 79 files.

## How this surfaced

P2.5 Group B ported TS's test-runner LeakSanitizer verdicts (a leaking test
FAILS even at exit 0 — test-runner.ts:835-843). TS-emitted binaries pass;
self-hosted-emitted binaries leak across 50 corpus files. The debt is
INVISIBLE on the macOS dev box (ASan cannot arm there — the compile-side
probe skips it), so Linux CI is the only detector.

## Interim state (the staging ratchet)

The verdict default stays ON (TS parity). The two self-hosted CI jobs
(tier-1 gates + hollow sweep in `.github/workflows/test.yml`) set
`YO_TEST_LEAK_VERDICT=0`: ASan/LSan still run and REPORT, but a leak alone
does not fail the test there. **Deleting those two env lines is the
campaign's finishing flip.** Everything else (TS legs, local runs, user
invocations) keeps full verdicts.

## Known classes

- `closure_capture_rc_leak.test.yo` is IN the list — the closure-capture
  class has a dedicated test that presumably asserts the balance the emitter
  does not yet keep under LSan.
- The sync-await FUTURE class is FIXED; awaits inside state machines and
  closure/effect captures are the prime remaining suspects (async_await
  still fails with only a subset passing — per-construct leaks beyond the
  top-level future).
- `plans/archive/RC_POLICY_MECHANISM_SPLIT.md` and the RC-completion
  priority notes are the architectural map; memory-note
  `empty-string-drop-fallback-class` records the drop-lowering fallback trap
  (audit every `true => ""` in drop/dup lowerings first — that class is
  silent by construction).
- **The `own`-param-of-a-generic class is FIXED (2026-09-05,
  `issues/fixed/dyn-box-dispose-is-emitted-with-an-empty-body.md`).** The
  callee-side binding of an `own(name) : T` parameter was not marked owning at
  the CALL-TIME binders, and a `generic(...)` function defers its body eval —
  so every such parameter lost its scope-end drop while the body's store kept
  its `___dup`. `box` is one, and `dyn(value_type)` / `AnyError` go through it,
  so this leaked on every boxed payload and every thrown error with a
  String/struct/enum payload. Several of the 50 files below should clear; the
  Linux LeakSanitizer verdict is the only way to confirm which.

## The 50 files (PR #122 round-3 sweep, results.txt verbatim paths)

- tests/algebraic_effects.test.yo
- tests/arc.test.yo
- tests/async_await.test.yo
- tests/bootstrap_verification.test.yo
- tests/cli/arg_parser.test.yo
- tests/closure.test.yo
- tests/closure_capture_rc_leak.test.yo
- tests/closure_param_forwarding.test.yo
- tests/collection_literals.test.yo (renamed `tests/collection_constructors.test.yo` by macro plan B3, 2026-10-20; the literals it exercised are deleted)
- tests/collections/hash_map.test.yo
- tests/derive.test.yo
- tests/dyn.test.yo
- tests/encoding/base64.test.yo
- tests/encoding/hex.test.yo
- tests/error.test.yo
- tests/fn.test.yo
- tests/fs/dir.test.yo
- tests/fs/file.test.yo
- tests/fs/fs_convenience.test.yo
- tests/fs/metadata.test.yo
- tests/fs/temp.test.yo
- tests/fs/walker.test.yo
- tests/gc_cleanup_exit.test.yo
- tests/http/http.test.yo
- tests/imm_map.test.yo
- tests/imm_set.test.yo
- tests/imm_sorted_map.test.yo
- tests/imm_sorted_set.test.yo
- tests/imm_string.test.yo
- tests/imm_threading.test.yo
- tests/imm_vec.test.yo
- tests/impl.test.yo
- tests/iterator_combinators.test.yo
- tests/net/addr.test.yo
- tests/net/dns.test.yo
- tests/net/tcp.test.yo
- tests/net/udp.test.yo
- tests/option_result_combinators.test.yo
- tests/process/command.test.yo
- tests/rc.test.yo
- tests/ref_field_borrow.test.yo
- tests/regex/regex.test.yo
- tests/sync/atomic.test.yo
- tests/sync/channel.test.yo
- tests/sync/once.test.yo
- tests/sync/rwlock.test.yo
- tests/sync/waitgroup.test.yo
- tests/sys/bufio.test.yo
- tests/sys/timer.test.yo
- tests/encoding/toml.test.yo
