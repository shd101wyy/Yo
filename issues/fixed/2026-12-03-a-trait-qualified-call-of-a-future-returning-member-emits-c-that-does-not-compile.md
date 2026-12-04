# A trait-qualified call of a future-returning member, `(W <: Writer).flush(&x, io)`, emits C that does not compile

**Severity:** S2 — a valid program fails at the C compiler (rc 1).

- Filed: 2026-12-03 by lane v84-e3 (ERRORS_AS_VALUES E-3b), with a stage 1 of `07a6dc06b`.
- Status: fixed on develop before it was filed, by #2249 (`issues/fixed/2026-12-03-a-future-value-is-handled-as-a-cell-where-its-type-is-the-declared-result.md`). The trait-qualified call was not the cause. Closed 2026-12-04 by lane v84-fix-bound with a regression test for the trait-qualified shape.

## What failed

On branch `v0284/e3b-fs`, `yo test tests/io/bufio.test.yo --std-path ./std --parallel 1`,
after `BufWriter(W).flush` in `std/io/bufio.yo` was changed to
`e.io.await((W <: Writer).flush(&self._inner, io), e)`:

```text
tests/io/.yo_selftest_batch_1407220_1_0.bin.c:27971:107: error: operand of type '_file____home_temp_31296061776203176310_fut_t' (aka 'struct _file____home_temp_31296061776203176310_fut_t_struct') where arithmetic or pointer type is required
```

Four such errors, two per `BufWriter(File)` instantiation.

## Cause

The four errors are not at the trait-qualified call. With e3b's stage 1
(`yo-out` of the `v84-e3b` worktree, built from a develop base before #2249)
and the e3b tip `b067bfe09`, the kept batch C places them at
`std/io/index.yo:87` (twice) and `std/io/index.yo:132` (twice): the
`Reader.read_to_end` and `Writer.write_all` trait defaults awaiting
`Self.read(...)` and `Self.write(...)` on `BufReader(File)` / `BufWriter(File)`.
That is shape 1 of #2249: a call in a trait default typed by the trait's
declared result (the erased future) was cast to a cell pointer, while the
generic impl's method returns its future's value (AFA-2, #2240).

#2249 was merged to develop at `3a218d061` (2026-12-03). The e3b stage 1 was
built from a base before it, so the bufio batch kept failing there, and the
failure was attributed to the line just edited.

## Verification

- e3b tip `b067bfe09` (with the workaround), stage 1 of develop `d6db05aaa`:
  `tests/io/bufio.test.yo` 14 passed.
- The same tree with e3b's pre-#2249 stage 1: the four errors above, all in
  `std/io/index.yo`.
- The trait-qualified call of a future-returning member on a generic impl's
  field, with a same-name inherent async method on the concrete type, compiles
  and runs on develop: `tests/async-await.test.yo` "Test a generic impl awaits
  its bound's future-returning method on a field, not the inherent one"
  (`qualified_ping`).
