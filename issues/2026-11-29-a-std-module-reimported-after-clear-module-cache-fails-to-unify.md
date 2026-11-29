# A std module imported a second time after `clear_module_cache()` fails to unify its types

**Severity:** S3 — only an in-process caller that loads several files with `clear_module_cache()` between them sees it (the `_load_error` helper of `tests/internal/verifier-ghost.test.yo`); `yo check` and `yo verify` clear the cache once per run, before the prelude is loaded, so no user does. The load fails with `Cannot unify incompatible struct types: "ArrayList(u8)" and "ArrayList(u8)"` instead of the file's own diagnostic.

- Filed: 2026-11-29. Found while gating SPEC_AND_PROOF PR 1b: one test that loaded four E0930 fixtures in a row failed on the fourth.
- Status: open.
- Reproduces on a stage 1 of `c2e19cda1` (the PR 1b branch; its loader is develop's).
- No duplicate: `issues/fixed/seed-built-stage1-array-fill-method-miss.md` is the CLI-side twin (a prelude evaluated twice); here the prelude is kept and a module under it is evaluated twice.

## Reproducer

An internal test: the process must import one std module from two files, with `clear_module_cache()` between the loads. With the `_load_error` and `io` of `tests/internal/verifier-ghost.test.yo` and the fixtures of `196d86540`:

```yo
test("four loads in one process", {
  a := _load_error(String.from("./tests/spec/fixtures/negative/spec-fn-ensures.yo"), io);
  b := _load_error(String.from("./tests/spec/fixtures/negative/spec-fn-loop.yo"), io);
  c := _load_error(String.from("./tests/spec/fixtures/negative/unit-ghost-fn-no-ensures.yo"), io);
  d := _load_error(String.from("./tests/spec/fixtures/negative/axiom-with-body.yo"), io);
  assert(
    a.contains(String.from("E0930")) && (b.contains(String.from("E0930")) && c.contains(String.from("E0930"))),
    `the first three loads report E0930`
  );
  assert(d.contains(String.from("E0930")), `axiom-with-body, got: ${d}`);
});
```

Run with `yo test tests/internal/verifier-ghost.test.yo --test-name-pattern "four loads" -v`.

Expected: all four loads report E0930. Each one does in a test of its own (`--test-name-pattern E0930`: 7 passed).

## Output

The assert on `d` fails (2026-11-29 13:09, `-v`):

```text
    an assumed() lemma with a body, got: error: Cannot unify incompatible struct types: "ArrayList(u8)" and "ArrayList(u8)"
        --> std/string/string.yo:138:37
        |
    138 |       .Ok(_) => .Ok(Self.from_bytes(bytes)),
        |                                     ^^^^^

    note: while importing this module (import chain collapsed — the error above is from the imported file)
        --> std/string/index.yo:24:19
        |
     24 | _string :: import("./string.yo");
        |                   ^^^^^^^^^^^^

    note: while importing this module (import chain collapsed — the error above is from the imported file)
        --> std/assert.yo:1:1
        |
      1 | //! Runtime assertion and panic functions.
        | ^^^^^^^^^

    note: while importing this module (import chain collapsed — the error above is from the imported file)
        --> ./tests/spec/fixtures/negative/axiom-with-body.yo:4:22
        |
      4 | { assert } :: import("std/assert");
        |                      ^^^^^^^^^^^
```

The first three loads report their E0930. The third fixture is the first to import `std/assert`; the fourth is the second.

## Root cause (first pass)

`clear_module_cache()` (`src/evaluator/module-loader.yo`) empties the module, loading and import-edge caches and nothing else: the cached prelude env and the process-wide registries stay (by design, `src/main.yo`: "the prelude env is the biggest thing surviving `clear_module_cache()`"; the clean universe is `mm_reset`). `_load_error` calls it before every load. The first import of `std/assert` finds `std/string` and `ArrayList` already evaluated in the cached prelude's era. The next `clear_module_cache()` drops them, the second import evaluates `std/string` again, and the `ArrayList(u8)` it sees is not the one the surviving prelude env hands to `String.from_bytes`. Not isolated: which of the two identities is minted where.

Until it is fixed, an in-process test keeps one such load per test (each test runs in its own process), or preloads the prelude once and calls `mm_invalidate_document(path)` per file, as `tests/internal/diagnostics-registry-examples.test.yo` does.

## Test

Lands with the fix: the four-load test above, in `tests/internal/verifier-ghost.test.yo`. Until then the four fixtures are one test each there.
