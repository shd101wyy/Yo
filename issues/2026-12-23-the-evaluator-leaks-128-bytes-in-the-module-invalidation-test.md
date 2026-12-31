# The evaluator leaks 128 bytes in `tests/internal/module-invalidation.test.yo`

**Severity:** S3: a small leak in the compiler. CI runs internal tests with `YO_TEST_LEAK_VERDICT=0` and does not see it.

Found 2026-12-23 while gating #2663, on develop at 32667547e0 and on that branch alike.

## Symptom

`yo test tests/internal/module-invalidation.test.yo --std-path ./std --parallel 1` with the leak check on fails 11 of its
12 tests, each with the same report ("captures: a captured frame slice survives the frame shrinking" is clean):

```
SUMMARY: AddressSanitizer: 128 byte(s) leaked in 4 allocation(s).
```

LeakSanitizer reports two groups of two 32-byte buffers, each allocated by a `push`. The amount does not depend on the
test.

## Where

In both groups the `push` is called from `_evaluate_function_call_unanchored` (`src/evaluator/calls/function.yo`); the
offsets were mapped to functions by hand in one of the 12 runs, the source line was not. Not found: which list, and
which of its exits forgets it.

The other known leaks of this kind:
[2026-10-18-four-compile-test-cases-fail-the-local-leak-verdict-on-develop.md](2026-10-18-four-compile-test-cases-fail-the-local-leak-verdict-on-develop.md).
