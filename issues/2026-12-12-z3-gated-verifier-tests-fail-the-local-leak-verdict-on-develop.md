# Z3-gated verifier tests fail the local leak verdict on develop

**Severity:** S3 — with `YO_TEST_Z3=1` and the default leak verdict, a local run of the verifier's `tests/internal` files reports LeakSanitizer leaks in the batch binary; CI runs these files with `YO_TEST_LEAK_VERDICT=0` and cannot see them. No assertion fails.

Filed 2026-12-12 while gating LH-2 (`plans/backlog/LEXICAL_HANDLERS.md` §7.4), whose new verifier tests fail the same way.

## Symptom

On develop at `01c9756f9`, in a clean worktree of that commit, with a compiler built from `v0288/lh2`:

```bash
YO_TEST_Z3=1 yo test tests/internal/verifier-trait-variance.test.yo --std-path ./std --parallel 1 --compile-timeout-ms 2400000
YO_TEST_Z3=1 yo test tests/internal/verifier-negative.test.yo --std-path ./std --parallel 1 --compile-timeout-ms 2400000
```

```text
  ✗ trait variance: weakened requires + strengthened ensures PROVE
    Memory leak detected:
  ✗ trait variance: STRENGTHENED requires REFUTES at i == 0
    Memory leak detected:
  ✗ trait variance: the INLINE clause spelling loads and proves (was the clause-corruption blocker)
    Memory leak detected:
  ✗ positive battery: every function in verify_straight_line proves
  ✗ an uncontracted pure fn is transparent to specs; one that prints is refused by name
```

With `-v`, the first test's report is three `Direct leak of 32 byte(s) in 1 object(s)` blocks and three `Indirect leak of 112 byte(s) in 2 object(s)` blocks; the batch binary is unsymbolized and removed after the run. Every trait-variance test that leaks has an `impl` member that declares its own clauses, so it registers an `impl-variance@…` task; the tests whose members inherit the trait's clauses do not leak. On `v0288/lh2` the same run also reports leaks in two `verifier-law.test.yo` tests (a proof block citing a lemma) and one `verifier-refine.test.yo` test; those were not run on the baseline.

`tests/internal/verifier-ghost.test.yo` fails the same way without `YO_TEST_Z3` (found 2026-12-12 by the v0.2.88 lane
`gen23`). A stage 1 of develop `6cb0c906f`, run on its own tree with the default leak verdict, fails five tests, each
with `Memory leak detected:` and no failed assertion; the same five fail on `v0288/gen3`, and with
`YO_TEST_LEAK_VERDICT=0` the file passes:

```text
  ✗ ghost(...) takes a binding or a lemma call — a push is E0929
  ✗ a lemma body that panics is E0930 — a proof ends normally
  ✗ a logic function with a panic arm is E0930 — a value on every path
  ✗ a lemma without ensures is E0930 — a lemma must claim something
  ✗ an assumed() lemma with a body is E0930 — an axiom has no proof
```

All five are negative cases: a ghost or erased-function form error stops the evaluation. A batch whose cases stop on an
error may leak what the stopped evaluation built, as the registry-examples batch does
(`issues/2026-12-12-try-match-generic-impls-scratch-environments-leak-in-the-registry-examples-batch.md`).

`tests/internal/verifier-law.test.yo` leaks in almost every test now (measured 2026-12-23): with `YO_TEST_Z3=1` and the
default leak verdict, 21 of its 22 tests fail, each only with `Memory leak detected`, on `05afe652a4`. Three of them on
develop `992edaf661`:

| Test | Leaked |
| --- | --- |
| a law with no ensures is rejected | 128 bytes in 4 allocations |
| a true law PROVES from the callee's contract alone | 128 bytes in 4 allocations |
| a proof block cites a lemma and the law PROVES | 272 bytes in 7 allocations |

The first test stops on a form error before it proves anything and leaks the same as the second. In all three, the
leaks of 128 bytes are two of 64 bytes, two objects each, with the same first seven frames; the third adds 32 bytes
from those frames and 112 bytes in 2 objects allocated through `__yo_rc_alloc`.

## Root cause

Not located. The `impl-variance` pattern points at the variance task's construction (`register_impl_variance_task`, `src/evaluator/builtins/contracts.yo`) or its walk; a symbolized run (the batch binary kept and read with `addr2line`) is the next step.

## Test

The tests above fail under the default leak verdict and pass once the leak is fixed; CI should then drop `YO_TEST_LEAK_VERDICT: "0"` from the verifier steps of the `verify` job.
