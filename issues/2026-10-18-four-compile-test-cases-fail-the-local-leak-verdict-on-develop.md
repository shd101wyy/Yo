# Four `tests/internal/compile.test.yo` cases fail the local leak verdict on develop

**Severity:** S3 — a local `yo test tests/internal/compile.test.yo` reports 4 failed tests from LeakSanitizer leak reports of compiler allocations in the test batch; CI runs with `YO_TEST_LEAK_VERDICT=0` and cannot see them.

Filed 2026-10-18 while gating #1429 (decision 39 Generation A), whose
`compile.test.yo` run failed the same way.

## Symptom

On develop at 5425cd7bf, built as `yo-dev-5425cd7bf` and run in a clean
worktree of that commit:

```bash
yo-dev-5425cd7bf test tests/internal/compile.test.yo --parallel 1 --std-path ./std -v
```

```
  ✗ the --sanitize address probe consults the chosen --c-compiler, not the system cc
  ✗ the ASan DLL directory goes on PATH once, however many batches apply it
  ✗ a value enum's drop and dup are one function each, not a switch per site
  ✗ a specialization reached through a call gets the hashed C name, not its raw signature
4 failed
```

Each failure is `Memory leak detected:` with LeakSanitizer's report for
the batch binary. The run has 25 `Direct leak` blocks in all: eight of
40 bytes (each with two 20-byte indirect leaks), plus blocks of 448 B to
about 12 KB.

#1429's tree-built compiler (develop 4d7c15caa plus the branch) shows the
same four tests with the same 25 blocks. The eight 40-byte blocks and the
small sizes match exactly; the multi-KB sizes differ by a few hundred
bytes. So the leaks are develop's, not the branch's.

## Analysis (traced 2026-10-18; symbolized rerun)

A rerun with `ASAN_SYMBOLIZER_PATH` (nix llvm-symbolizer) and
`YO_KEEP_BATCH=1` names the classes. The four tests are the ones that drive
the compiler in process:
- the ASan probe;
- the PATH helper;
- two emit checks that compile a program and read the C.

Per-test verdict windows (the checker's totals grow per window):

```text
the ASan probe …              SUMMARY: 22669 byte(s) leaked in 340 allocation(s)
the PATH helper …             SUMMARY: 120 byte(s) leaked in 4 allocation(s)
a value enum's drop and dup … SUMMARY: 59057 byte(s) leaked in 875 allocation(s)
a specialization reached …    SUMMARY: 59569 byte(s) leaked in 883 allocation(s)
```

The PATH helper (no compile) leaks only two 40-byte `String` cells with
their buffers — module-init literals of the test module itself. Everything
else is ONE class: **64-byte `Token` Rc cells** (151 + 130 + 43 in the probe
window; hundreds more in the emit-check windows), allocated through the
lexer chain — `next_token`-with-position ← the tokenize loop ← `tokenize`
← the parse entry — reached from `run_compile` inside the test. They are
UNREACHABLE but alive (their reference counts never reach zero), so this is
NOT a process-lifetime cache: **the leak grows by roughly 59 KB per
in-process compile** — the two emit-check windows each carry their own
compile's Tokens on top of the probe's. A resident compiler (watch mode,
LSP) recompiling in one process accumulates without bound.

This is the same reference-hygiene debt the self-hosted umbrella tracks
(`issues/fixed/self-hosted-emit-leaks-remaining-classes.md`, S1, OPEN — "the map
for the next RC campaign"): compiler values whose `+1` references are taken
during evaluation and never released. Fixing it is that campaign's work —
a per-allele hunt through the evaluator's Token flows — not a one-site
patch; a targeted fix of the same shape as the warnings-stash one
(`issues/fixed/2026-10-16-the-warnings-stash-test-leaks-under-leak-verdicts.md`)
was checked for and is not what these stacks show: there is no single
early-return-shaped site, the Tokens fan out through the parse/eval of the
compiled program.

**Verdict (2026-10-18): real leaks, growing per compile, reclassified as a
measured sub-case of the self-hosted reference-hygiene debt rather than a
standalone bug with its own fix. The local leak-verdict failures of
`tests/internal/compile.test.yo` stay expected until that campaign lands;
CI stays ratcheted off for them (`YO_TEST_LEAK_VERDICT=0` in the two
self-hosted legs), which is the umbrella's interim state.**

**Re-check 2026-10-20 (darwin, the v0.2.67 prep box): not measurable
there.** On macOS 26.6 with the clang on that box's PATH (the nix
clang-wrapper 21.1.7), an AddressSanitizer build of a three-line leaking C
program spins at 90% CPU at start and never exits (a build with Apple's
`/usr/bin/clang` hangs the same way, as the review reproduced), so no binary built there
can produce a LeakSanitizer report (the compiler's `--sanitize address` probe
in `src/main.yo` guards exactly this hang with a 3-second `kill -9`). That
matches the umbrella's note that the debt is invisible on a macOS
dev box. The four failures reproduce only where LeakSanitizer arms (Linux,
as in the measurement above). Nothing in the verdict changed.

**Wider local picture, 2026-10-20/21 (Linux x86_64).** A full
`tests/internal` run with the default leak verdict
(`YO_TEST_IN_PROCESS=1 YO_TEST_FORK=4`, the tree-built binary of
`perf/acyclic-compiler-containers` on develop `7def2203b`) failed 86 of
1,422 tests, every one a `Memory leak detected:` verdict and none an
assertion. Besides this file's four, the failing files were
`lsp_protocol` (19), `check_watch` (12), `module_invalidation` (11), the
`verifier_*` files (28 in all), `module_prelude_outcome` (3),
`doc_command` (3), `recursive_enum` (2), `context_index` (2),
`type_trait_methods` (1) and `diagnostics_registry_examples` (1). How
much of this is develop's own debt is verified for six of the 86 only:

- `recursive_enum` (2) fails the same two tests, run alone, with
  develop's `7def2203b` stage 1 and with the branch's;
- `verifier_assumed` (3) and `verifier_contract_splice` (1) fail by the
  same test names with another session's develop `7def2203b` stage 1.

The other 80 are attributed to develop only because every failing name
also fails in another develop-based branch's leak-verdict-on run (the
same names or a superset per file), and that branch is a different tree.
They are NOT yet verified against develop's own binary. That mattered for
`lsp_protocol` and `check_watch` in particular: the branch changes which
`JsonObjBuilder` (`src/lsp/protocol.yo`) and `EvalValue`-holding cells
register with the collector, which can move a LeakSanitizer verdict. So
those two and `type_trait_methods` were run alone, with the default leak
verdict, on develop's stage 1 (a `7def2203b` worktree) and on the branch's
(2026-10-21, Linux x86_64). Each fails the same number of tests on both,
every failure a `Memory leak detected:` verdict: `lsp_protocol` 19 and 19,
`check_watch` 12 and 12, `type_trait_methods` 1 and 1 (and
`recursive_enum` 2 and 2 again). That makes 38 of the 86 verified as
develop's own; the other 48 keep the indirect attribution above. CI stays
off for all of them, as for the four cases above.

**Re-check 2026-10-20 (Linux x86_64): the verifier tests that drive the
compiler in process show the same class.** A run of the 20
`tests/internal/verifier*.test.yo` files
(`YO_TEST_IN_PROCESS=1 YO_TEST_MAX_RSS_MB=12000`) reports 28 of 143 tests
failed, every one `Memory leak detected:` and nothing else: `verifier.test.yo`
(which never evaluates a fixture through the compiler) passes, and the failures
sit in the files that evaluate a fixture through the compiler
(13 files: `verifier_assumed` 3, `_contract_splice` 1, `_ghost` 3,
`_law` 4, `_list_len` 1, `_loops` 2, `_match` 2, `_negative` 3,
`_quantifiers` 2, `_refine` 2, `_spec_refine` 1, `_strip` 2,
`_twostate` 2). The develop binary at
7def2203b, run per file in the default mode on `verifier_assumed` and
`verifier_contract_splice`, gives the same verdicts and byte-identical leak
reports (the assumed-argument case: 151 + 130 + 43 objects of 64 B, the
Token cells above; `SUMMARY: 22549 byte(s) leaked in 336 allocation(s)`).
The perf/acyclic-compiler-containers branch's full in-process run gives the
same 143 verdicts. Nothing in the verdict changed; these tests join the
expected local failures.

**Re-check 2026-10-25 (Linux x86_64): the two code-spill cases #1550 added
on 2026-10-23 show the same class.** On develop `ec701e967` plus
`fix/mimalloc-missing-vendor-hard-error` (that branch's `run_compile` change
only touches `--allocator mimalloc`), `compile.test.yo` in the default mode
fails 6 of 6. Those are the four cases above plus "a code spill that is gone
or holds other bytes fails the compile" and "a compile splices only its own
spill, by its byte count, and removes dead compiles' spills", and every
failure is `Memory leak detected:`. With `YO_TEST_LEAK_VERDICT=0`, CI's
setting, all 6 pass. That run was not repeated on plain develop.

## Also `module_invalidation.test.yo` B2 (2026-11-05)

`tests/internal/module_invalidation.test.yo`'s "B2: re-analysis keeps the
memo and trait-default registries flat" fails the same way locally:
`Memory leak detected:`, the other 11 tests pass. Develop `ac14b5d50`, built
as a tree binary and run in a clean snapshot of that commit with
`--test-name-pattern "trait-default registries flat"`, fails identically, so
it is develop's. Found gating `fix/trait-default-by-value-self`.

## Re-measure 2026-12-02 (Linux x86_64, WSL2): the Token class is gone

With the `v0283/leak-remeasure` stage 1 (`6855dc78a`, develop `e62ebb66c` plus
a std/net and io_uring-teardown fix that this file does not reach), leak
verdict on, `--allocator system`, clang, two of the four cases
(`--test-name-pattern "ASan DLL directory|value enum's drop and dup"`):

- "the ASan DLL directory goes on PATH once …" (2026-10-18: two 40-byte
  module-init `String` cells, 120 bytes) **passes**.
- "a value enum's drop and dup are one function each …" (2026-10-18:
  `59057 byte(s) leaked in 875 allocation(s)`, the 64-byte `Token` cells)
  still fails, but with `SUMMARY: AddressSanitizer: 154 byte(s) leaked in 11
  allocation(s)`: six direct leaks of 14–42 bytes (string buffers of 14 bytes
  each), every one grown by `String`'s append (`std/string/string.yo`) through
  `ArrayList.ensure_total_capacity`, called from the codegen's type
  declarations (`src/codegen/types/generation.yo`) under the drop/dup emission
  (`src/codegen/exprs/drop-dup.yo`) of `cond`, `match` and function-body
  generation. Not one `Token` cell is left.

Whether the remaining 154 bytes grow per in-process compile was not measured
(one compile per window here). The run took 1 h 25 min wall on a loaded box.

## Test

The four cases above, run locally with the default leak verdict, are the
reproducer. The symbolized evidence and the per-window totals are in the
agent logs (`~/Workspace/Yo-wt/vbd-logs/leakfix-v66/compile-diag.log`,
agent-box-local), and the kept batch binary
(`tests/internal/.yo_selftest_batch_572265_1_0.*`) maps every `yo_id_…`
frame to its source function.

## 2026-12-08: three cases on develop `bfadf49ba`

Lane v86-e5 ran this file with P-2's final stage 1 (develop's `src/` at `bfadf49ba`) on E-5a's tree. Its `compile.test.yo` only drops the `Exception` handler.

Three cases fail on the leak verdict and nothing else:

- "a value enum's drop and dup are one function each, not a switch per site"
- "a specialization reached through a call gets the hashed C name, not its raw signature"
- "a compile splices only its own spill, by its byte count, and removes dead compiles' spills"

The two ASan-probe cases now pass. Log: `~/Workspace/Yo-wt/v86-e5-logs/e5a-r3/tests_internal_compile.test.yo.log` (agent-box-local).

## 2026-12-20: `types_guards.test.yo`'s UnsafeCell case (Linux x86_64, WSL2)

`tests/internal/types-guards.test.yo`'s "UnsafeCell predicates see the stamped instantiation (the stamp and the predicate are two files)" fails the same way locally: `Memory leak detected:`, the file's other 41 cases pass, and with `YO_TEST_LEAK_VERDICT=0` all 42 pass. The case joined with the `UnsafeCell` change: it writes a fixture, preloads the real prelude in process (`mm_preload_prelude`) and evaluates the predicates over that module. Develop's own stage 1 — run 50528759392's `yo-stage1` (`4c83cdf097a705ae`), on develop `0b66f83e59` — passes the file's 41 cases under the same verdict (2026-12-20 08:52), so the verdict is this case's.

A symbolized run of that one case (2026-12-20, the change's integration stage 1 `a1925851faee`, `YO_KEEP_BATCH=1`, `ASAN_SYMBOLIZER_PATH` at the nix `llvm-symbolizer`): `SUMMARY: AddressSanitizer: 128 byte(s) leaked in 4 allocation(s)` — two direct blocks of two 64-byte objects, each grown by `ArrayList.push` under the evaluator's expression dispatch (the frames above it are the `(expr, env, ctx)` chain, recursive). That is the class traced above: buffers an in-process compile leaves alive. Whether the 128 bytes grow per in-process run was not measured. Log: `~/Workspace/Yo-wt/coord-logs/v91/igates/leaktrace-u0-types-guards.log` (agent-box-local).
