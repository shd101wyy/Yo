# The reserved-names test fails on the compiler-namespace `__yo_drop` head

**Severity:** S3 — a compiler self-test is red on develop; no program is compiled differently. The test's second row checks every name of `builtin_call_head_names` against the dispatch, and the list now holds a name the dispatch scan skips by design.

- Filed: 2026-12-01, found by lane v83-spec (SPEC_AND_PROOF PR 2) running `tests/internal/reserved-names.test.yo` as a Tier 1 file.
- Status: open. Reproduces on develop `a804ec59d` (the list and the test are unchanged on `1b2de0262`); introduced by #2195, which made `___drop` the compiler-only `__yo_drop` and kept `BF_DROP` in `builtin_call_head_names`.

## Reproducer

```bash
YO_TEST_LEAK_VERDICT=0 yo-out/x86_64-unknown-linux-gnu/bin/yo test ./tests/internal/reserved-names.test.yo --parallel 1
```

```text
  ✓ every identifier-spelled dispatch head is a reserved builtin call head
  ✗ every reserved builtin call head is a dispatch head, or a parse-time, statement or mutation-summary head
    Test failed with exit code 6
  ✓ a builtin type name is reserved unless identifier resolution reads a binding first
2 passed
1 failed
```

## Root cause

`builtin_call_head_names` (`src/expr.yo`) pushes `BF_DROP`, whose value is `"__yo_drop"`. The test's `_dispatch_heads` scans `_evaluate_expression` and drops every head that starts with `__yo_` (the compiler's namespace is reserved by its own rule, E0407 for any `__yo_` binder). So `__yo_drop` is in the reserved list and never in the scanned heads, and the row "every reserved builtin call head is a dispatch head" fails on it.

## Fix direction

One of the two sides has to agree with the other: either `builtin_call_head_names` stops listing `__yo_` heads (they are reserved by `is_yo_namespace_name` already), or the test's second row exempts them as its first row's scan does. The first keeps one rule per namespace.
