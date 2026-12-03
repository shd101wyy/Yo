# A trait-qualified call of a future-returning member, `(W <: Writer).flush(&x, io)`, emits C that does not compile

**Severity:** S2 — a valid program fails at the C compiler (rc 1).

- Filed: 2026-12-03 by lane v84-e3 (ERRORS_AS_VALUES E-3b), with a stage 1 of `07a6dc06b`.
- Status: open, not reduced. Reproduces on branch `v0284/e3b-fs` with `yo test tests/io/bufio.test.yo --std-path ./std --parallel 1`, after `BufWriter(W).flush` in `std/io/bufio.yo` was changed to `e.io.await((W <: Writer).flush(&self._inner, io), e)` (the workaround for `issues/2026-12-03-a-generic-impl-body-calls-the-specializations-inherent-method-instead-of-the-bound-traits.md`).

## What fails

```text
tests/io/.yo_selftest_batch_1407220_1_0.bin.c:27971:107: error: operand of type '_file____home_temp_31296061776203176310_fut_t' (aka 'struct _file____home_temp_31296061776203176310_fut_t_struct') where arithmetic or pointer type is required
```

Four such errors, two per `BufWriter(File)` instantiation. An `io.async`
future value (`fut_t`, a struct of captures) is used where the generated code
expects a pointer: the trait-qualified call path hands the awaited future to
the await lowering by value instead of through the heap state the ordinary
method call path allocates.

## Cause

Not traced. The `(T <: Trait).member(...)` call form goes through a different
dispatch than `x.member(...)`; its result is evidently not marked as a future
that needs the state-machine allocation.
